//
//  KomgaSourceRunner.swift
//  AidokuSources
//

import Foundation

public actor KomgaSourceRunner: SourceRunner {
    public static let sourceKeyPrefix = "komga"

    public let sourceKey: String
    public nonisolated let features = SourceFeatures(
        providesListings: true,
        providesHome: true,
        dynamicFilters: true,
        dynamicSettings: true,
        dynamicListings: true,
        providesImageRequests: true,
        providesBaseUrl: true,
        handlesNotifications: true,
        handlesBasicLogin: true
    )

    private var name: String
    private var server: String
    private let helper: KomgaHelper
    private let settings: any SettingsStore
    private var lastWorkingMirror: URL?

    public init(
        sourceKey: String,
        name: String,
        server: String,
        network: any NetworkClient,
        settings: any SettingsStore
    ) {
        self.sourceKey = sourceKey
        self.name = name
        self.server = server
        self.settings = settings
        self.helper = KomgaHelper(sourceKey: sourceKey, network: network, settings: settings)
    }

    public func getSearchMangaList(query: String?, page: Int, filters: [FilterValue]) async throws -> MangaPageResult {
        var mirror = lastWorkingMirror
        defer { lastWorkingMirror = mirror }
        let (sort, conditions) = try await helper.getConditions(filters: filters)
        let sortOption = [
            "metadata.titleSort",
            "createdDate",
            "lastModifiedDate",
            "readDate",
            "booksMetadata.releaseDate",
            "name",
            "booksCount",
            "random",
        ][min(sort.value, 7)]
        let res: KomgaPageResponse<[KomgaSeries]> = try await helper.request(
            path: "api/v1/series/list?page=\(page - 1)&size=20&sort=\(sortOption)%2C\(sort.ascending ? "asc" : "desc")",
            method: .post,
            body: .init(
                condition: .allOf([.deleted(false)] + conditions),
                fullTextSearch: (query?.isEmpty ?? true) ? nil : query
            ),
            lastWorkingMirror: &mirror
        )
        let baseUrl: URL
        if let mirror {
            baseUrl = mirror
        } else {
            baseUrl = try await helper.getConfiguredServer()
        }
        return MangaPageResult(
            entries: res.content.map { $0.intoManga(sourceKey: sourceKey, baseUrl: baseUrl) },
            hasNextPage: res.totalPages > page
        )
    }

    public func getMangaUpdate(manga: MangaEntry, needsDetails: Bool, needsChapters: Bool) async throws -> MangaEntry {
        let baseUrl = try await helper.getConfiguredServer()
        var mirror = lastWorkingMirror
        defer { lastWorkingMirror = mirror }
        var manga = manga

        if needsDetails {
            let series: KomgaSeries = try await helper.request(
                path: "api/v1/series/\(manga.key)",
                lastWorkingMirror: &mirror
            )
            manga = manga.copy(from: series.intoManga(sourceKey: sourceKey, baseUrl: mirror ?? baseUrl))
        }

        if needsChapters {
            let useChapters = await settings.getBool("\(sourceKey).useChapters") ?? false
            let chapters: KomgaPageResponse<[KomgaBook]> = try await helper.request(
                path: "api/v1/books/list?unpaged=true&sort=metadata.numberSort%2Cdesc",
                method: .post,
                body: .init(condition: .allOf([
                    .seriesId(manga.key),
                    .deleted(false),
                ])),
                lastWorkingMirror: &mirror
            )
            manga.chapters = chapters.content
                .filter { $0.media.mediaProfile != "EPUB" || $0.media.epubDivinaCompatible }
                .map { $0.intoChapter(baseUrl: mirror ?? baseUrl, useChapters: useChapters) }
        }
        return manga
    }

    public func getPageList(manga: MangaEntry, chapter: ChapterEntry) async throws -> [Page] {
        var mirror = lastWorkingMirror
        defer { lastWorkingMirror = mirror }
        let pages: [KomgaPage] = try await helper.request(
            path: "api/v1/books/\(chapter.key)/pages",
            lastWorkingMirror: &mirror
        )
        let baseUrl: URL
        if let mirror {
            baseUrl = mirror
        } else {
            baseUrl = try await helper.getConfiguredServer()
        }
        let pageBaseUrl = URL(string: "api/v1/books/\(chapter.key)/pages/", relativeTo: baseUrl)
        return pages.compactMap { page in
            let convert = if !["image/jpeg", "image/png", "image/gif", "image/webp"].contains(page.mediaType) {
                "?convert=png"
            } else {
                ""
            }
            guard let url = URL(string: "\(page.number)\(convert)", relativeTo: pageBaseUrl) else { return nil }
            return Page(content: .url(url: url))
        }
    }

    public func getMangaList(listing: Listing, page: Int) async throws -> MangaPageResult {
        var mirror = lastWorkingMirror
        defer { lastWorkingMirror = mirror }
        let baseUrl = try await helper.getConfiguredServer()

        if listing.id.hasPrefix("library-") {
            let id = String(listing.id.dropFirst("library-".count))
            let res: KomgaPageResponse<[KomgaSeries]> = try await helper.request(
                path: "api/v1/series/list?page=\(page - 1)&size=20&sort=metadata.titleSort%2Casc",
                method: .post,
                body: .init(condition: .allOf([.libraryId(id), .deleted(false)])),
                lastWorkingMirror: &mirror
            )
            return MangaPageResult(
                entries: res.content.map { $0.intoManga(sourceKey: sourceKey, baseUrl: mirror ?? baseUrl) },
                hasNextPage: res.totalPages > page
            )
        }
        return MangaPageResult(entries: [], hasNextPage: false)
    }

    public func getListings() async throws -> [Listing] {
        var mirror = lastWorkingMirror
        defer { lastWorkingMirror = mirror }
        let libraries: [KomgaLibrary] = try await helper.request(
            path: "api/v1/libraries",
            lastWorkingMirror: &mirror
        )
        return libraries.map { Listing(id: "library-\($0.id)", name: $0.name) }
    }

    public func getImageRequest(url: String, context: PageContext?) async throws -> ImageRequestInfo {
        guard let url = URL(string: url) else { throw SourceError.message("INVALID_URL") }
        var headers: [String: String] = ["Accept": "image/*"]
        if let auth = await helper.getAuthorizationHeader() {
            headers["Authorization"] = auth
        }
        return ImageRequestInfo(url: url, headers: headers)
    }

    public func getBaseUrl() async throws -> URL? {
        try await helper.getConfiguredServer()
    }

    public func getSettings() async throws -> [Setting] {
        [
            Setting(
                title: "SOURCE_NAME",
                value: .group(.init(items: [
                    Setting(
                        key: "name",
                        notification: "name_change",
                        value: .text(.init(placeholder: "Komga", defaultValue: name, autocorrectionDisabled: true))
                    ),
                ]))
            ),
            Setting(
                title: "SERVER_URL",
                value: .group(.init(items: [
                    Setting(
                        key: "server",
                        notification: "server_change",
                        refreshes: ["settings", "listings", "content"],
                        value: .text(.init(
                            placeholder: "https://demo.komga.org",
                            defaultValue: server,
                            autocorrectionDisabled: true,
                            isURL: true
                        ))
                    ),
                ]))
            ),
            Setting(
                value: .group(.init(items: [
                    Setting(
                        key: "login",
                        title: "LOGIN",
                        requires: "server",
                        refreshes: ["content", "listings", "filters"],
                        value: .login(.init(method: .basic, useEmail: true))
                    ),
                ]))
            ),
            Setting(
                title: "OTHER_SETTINGS",
                value: .group(.init(items: [
                    Setting(
                        key: "useChapters",
                        title: "USE_CHAPTERS",
                        value: .toggle(.init(subtitle: "USE_CHAPTERS_TEXT"))
                    ),
                ]))
            ),
        ]
    }

    public func handleBasicLogin(key _: String, username: String, password: String) async throws -> Bool {
        let server = try await helper.getConfiguredServer()
        guard let testUrl = URL(string: "api/v2/users/me", relativeTo: server) else { return false }
        let auth = Data("\(username):\(password)".utf8).base64EncodedString()
        struct Response: Codable { let email: String }
        do {
            let response: Response = try await helper.network.object(
                from: NetworkRequest(
                    url: testUrl,
                    headers: [
                        "Authorization": "Basic \(auth)",
                        "Accept": "application/json",
                    ]
                )
            )
            return response.email == username
        } catch {
            return false
        }
    }

    public func handleNotification(notification: String) async throws {
        switch notification {
        case "name_change":
            let key = "\(sourceKey).name"
            let newValue = await settings.getString(key) ?? ""
            let normalized = newValue.trimmingCharacters(in: .whitespaces)
            if newValue != normalized {
                await settings.set(normalized, forKey: key)
                return
            }
            if newValue != name { name = newValue }
        case "server_change":
            let key = "\(sourceKey).server"
            let newValue = await settings.getString(key) ?? ""
            var normalized = newValue.trimmingCharacters(in: .whitespaces)
            if normalized.last == "/" { normalized.removeLast() }
            if newValue != normalized {
                await settings.set(normalized, forKey: key)
                return
            }
            if newValue != server { server = newValue }
        default:
            break
        }
    }
}
