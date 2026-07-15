//
//  KavitaSourceRunner.swift
//  AidokuSources
//

import Foundation

public actor KavitaSourceRunner: SourceRunner {
    public static let sourceKeyPrefix = "kavita"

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
        handlesBasicLogin: true,
        handlesWebLogin: true
    )

    private var name: String
    private var server: String
    private let helper: KavitaHelper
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
        self.helper = KavitaHelper(sourceKey: sourceKey, network: network, settings: settings)
    }

    public func getSearchMangaList(query: String?, page: Int, filters: [FilterValue]) async throws -> MangaPageResult {
        var baseUrl = try await helper.getConfiguredServer()
        let apiKey = await helper.getApiKey()
        let filter = helper.getSearchFilter(query: query, filters: filters)
        var mirror = lastWorkingMirror
        defer { lastWorkingMirror = mirror }
        let body = try JSONEncoder().encode(filter)
        let res: [KavitaSeries] = try await helper.request(
            path: "api/series/v2?pageNumber=\(page)",
            method: .post,
            body: body,
            lastWorkingMirror: &mirror
        )
        baseUrl = mirror ?? baseUrl
        return MangaPageResult(
            entries: res.map { $0.intoManga(sourceKey: sourceKey, baseUrl: baseUrl, apiKey: apiKey) },
            hasNextPage: res.count >= 20
        )
    }

    public func getMangaUpdate(manga: MangaEntry, needsDetails: Bool, needsChapters: Bool) async throws -> MangaEntry {
        var baseUrl = try await helper.getConfiguredServer()
        let apiKey = await helper.getApiKey()
        var mirror = lastWorkingMirror
        defer { lastWorkingMirror = mirror }
        var manga = manga

        if needsDetails {
            let series: KavitaSeries = try await helper.request(
                path: "api/Series/\(manga.key)",
                lastWorkingMirror: &mirror
            )
            let metadata: KavitaSeriesMetadata = try await helper.request(
                path: "api/Series/metadata?seriesId=\(manga.key)",
                lastWorkingMirror: &mirror
            )
            baseUrl = mirror ?? baseUrl
            manga = manga.copy(from: series.intoManga(sourceKey: sourceKey, baseUrl: baseUrl, apiKey: apiKey, metadata: metadata))
        }

        if needsChapters {
            let volumes: [KavitaVolume] = try await helper.request(
                path: "api/Series/volumes?seriesId=\(manga.key)",
                lastWorkingMirror: &mirror
            )
            baseUrl = mirror ?? baseUrl
            var chapters = volumes.flatMap { $0.intoChapters(baseUrl: baseUrl, apiKey: apiKey) }
            chapters.sort { a, b in
                if a.volumeNumber == b.volumeNumber {
                    return (a.chapterNumber ?? 0) > (b.chapterNumber ?? 0)
                }
                if a.volumeNumber == nil || b.volumeNumber == nil {
                    return (a.volumeNumber ?? 0) < (b.volumeNumber ?? 0)
                }
                return (a.volumeNumber ?? 0) > (b.volumeNumber ?? 0)
            }
            manga.chapters = chapters
        }
        return manga
    }

    public func getPageList(manga: MangaEntry, chapter: ChapterEntry) async throws -> [Page] {
        var baseUrl = try await helper.getConfiguredServer()
        let apiKey = await helper.getApiKey()
        var mirror = lastWorkingMirror
        defer { lastWorkingMirror = mirror }
        let chapterInfo: KavitaVolume.Chapter = try await helper.request(
            path: "api/Series/chapter?chapterId=\(chapter.key)",
            lastWorkingMirror: &mirror
        )
        baseUrl = mirror ?? baseUrl
        return (0..<chapterInfo.pages).compactMap { page in
            let path = "api/Reader/image?chapterId=\(chapterInfo.id)&page=\(page)&apiKey=\(apiKey)&extractPdf=true"
            return URL(string: path, relativeTo: baseUrl).map { Page(content: .url(url: $0)) }
        }
    }

    public func getMangaList(listing: Listing, page: Int) async throws -> MangaPageResult {
        var baseUrl = try await helper.getConfiguredServer()
        let apiKey = await helper.getApiKey()
        var mirror = lastWorkingMirror
        defer { lastWorkingMirror = mirror }

        if listing.id.hasPrefix("library-") {
            let id = String(listing.id.dropFirst("library-".count))
            let filter = KavitaFilterV2(statements: [
                .init(comparison: .equal, field: .libraries, value: id),
            ])
            let body = try JSONEncoder().encode(filter)
            let res: [KavitaSeries] = try await helper.request(
                path: "api/series/v2",
                method: .post,
                body: body,
                lastWorkingMirror: &mirror
            )
            baseUrl = mirror ?? baseUrl
            return MangaPageResult(
                entries: res.map { $0.intoManga(sourceKey: sourceKey, baseUrl: baseUrl, apiKey: apiKey) },
                hasNextPage: false
            )
        }
        return MangaPageResult(entries: [], hasNextPage: false)
    }

    public func getImageRequest(url: String, context: PageContext?) async throws -> ImageRequestInfo {
        guard let url = URL(string: url) else { throw SourceError.message("INVALID_URL") }
        var headers = ["Accept": "image/*"]
        _ = await helper.authorize(headers: &headers)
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
                        value: .text(.init(placeholder: "Kavita", defaultValue: name, autocorrectionDisabled: true))
                    ),
                ]))
            ),
            Setting(
                title: "SERVER_URL",
                value: .group(.init(items: [
                    Setting(
                        key: "server",
                        notification: "server_change",
                        refreshes: ["settings", "content"],
                        value: .text(.init(
                            placeholder: "https://demo.kavitareader.com",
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
                        value: .login(.init(method: .basic))
                    ),
                ]))
            ),
        ]
    }

    public func handleBasicLogin(key _: String, username: String, password: String) async throws -> Bool {
        let server = try await helper.getConfiguredServer()
        guard let url = URL(string: "api/account/login", relativeTo: server) else { return false }
        struct LoginBody: Encodable { let username: String; let password: String }
        struct LoginResponse: Decodable {
            let token: String?
            let apiKey: String?
            let refreshToken: String?
        }
        let body = try JSONEncoder().encode(LoginBody(username: username, password: password))
        do {
            let response: LoginResponse = try await helper.network.object(
                from: NetworkRequest(
                    url: url,
                    method: .post,
                    headers: [
                        "Accept": "application/json",
                        "Content-Type": "application/json",
                    ],
                    body: body
                )
            )
            if let token = response.token {
                await settings.set(token, forKey: "\(sourceKey).token")
            }
            if let apiKey = response.apiKey {
                await settings.set(apiKey, forKey: "\(sourceKey).apiKey")
            }
            if let refresh = response.refreshToken {
                await settings.set(refresh, forKey: "\(sourceKey).refreshToken")
            }
            return response.token != nil || response.apiKey != nil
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
