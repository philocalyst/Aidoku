//
//  SuwayomiSourceRunner.swift
//  AidokuSources
//

import Foundation

public actor SuwayomiSourceRunner: SourceRunner {
    public static let sourceKeyPrefix = "suwayomi"

    public let sourceKey: String
    public nonisolated let features = SourceFeatures(
        providesListings: true,
        dynamicFilters: true,
        dynamicSettings: true,
        providesImageRequests: true,
        providesBaseUrl: true,
        handlesNotifications: true,
        handlesBasicLogin: true
    )

    private var name: String
    private var server: String
    private let helper: SuwayomiHelper
    private let settings: any SettingsStore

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
        self.helper = SuwayomiHelper(sourceKey: sourceKey, network: network, settings: settings)
    }

    public func getSearchMangaList(query: String?, page: Int, filters: [FilterValue]) async throws -> MangaPageResult {
        struct Payload: Encodable {
            let variables: Variables
            let query = """
                query SearchManga($filter: MangaFilterInput, $orderBy: MangaOrderBy, $orderByType: SortOrder) {
                  mangas(condition: {inLibrary: true}, filter: $filter, orderBy: $orderBy, orderByType: $orderByType) {
                    nodes {
                      artist
                      author
                      id
                      thumbnailUrl
                      title
                      description
                      status
                      genre
                      url
                      realUrl
                    }
                  }
                }
                """
            struct Variables: Encodable {
                let filter: SuwayomiMangaFilterInput?
                let orderBy: SuwayomiMangaOrderBy?
                let orderByType: SuwayomiSortOrder?
            }
        }

        let baseUrl = try await helper.getConfiguredServer()
        var filter = SuwayomiMangaFilterInput()
        if let query, !query.isEmpty {
            filter.title = .includesInsensitive(query)
        }
        for f in filters {
            if case let .text(id, value) = f {
                if id == "author" { filter.author = .includesInsensitive(value) }
                if id == "artist" { filter.artist = .includesInsensitive(value) }
            }
        }

        let response: SuwayomiMangaResponse = try await helper.request(body: Payload(variables: .init(
            filter: filter,
            orderBy: .title,
            orderByType: .asc
        )))
        let entries = response.data.mangas.nodes.compactMap { $0.intoManga(sourceKey: sourceKey, baseUrl: baseUrl) }
        return MangaPageResult(entries: entries, hasNextPage: false)
    }

    public func getMangaUpdate(manga: MangaEntry, needsDetails: Bool, needsChapters: Bool) async throws -> MangaEntry {
        guard let mangaId = Int(manga.key) else { throw SourceError.message("INVALID_KEY") }

        struct Payload: Encodable {
            let variables: Variables
            let query = """
                query GetMangaUpdate($mangaId: Int!) {
                  manga(id: $mangaId) {
                    artist
                    author
                    description
                    id
                    status
                    thumbnailUrl
                    title
                    url
                    genre
                    realUrl
                  }
                  chapters(condition: {mangaId: $mangaId}, orderBy: SOURCE_ORDER, orderByType: DESC) {
                    nodes {
                      id
                      url
                      chapterNumber
                      name
                      uploadDate
                      scanlator
                      sourceOrder
                      mangaId
                    }
                  }
                }
                """
            struct Variables: Encodable {
                let mangaId: Int
            }
        }

        let baseUrl = try await helper.getConfiguredServer()
        let response: SuwayomiMangaUpdateResponse = try await helper.request(
            body: Payload(variables: .init(mangaId: mangaId))
        )

        var manga = manga
        if needsDetails, let updated = response.data.manga.intoManga(sourceKey: sourceKey, baseUrl: baseUrl) {
            manga = manga.copy(from: updated)
        }
        if needsChapters {
            manga.chapters = response.data.chapters.nodes.map { $0.intoChapter(baseUrl: baseUrl) }
        }
        return manga
    }

    public func getPageList(manga: MangaEntry, chapter: ChapterEntry) async throws -> [Page] {
        guard let chapterId = Int(chapter.key) else { throw SourceError.message("INVALID_KEY") }

        struct Payload: Encodable {
            let variables: Variables
            let query = """
                mutation GetPages($chapterId: Int!) {
                  fetchChapterPages(input: {chapterId: $chapterId}) {
                    pages
                  }
                }
                """
            struct Variables: Encodable {
                let chapterId: Int
            }
        }

        let baseUrl = try await helper.getConfiguredServer()
        let response: SuwayomiPagesResponse = try await helper.request(
            body: Payload(variables: .init(chapterId: chapterId))
        )
        return response.data.fetchChapterPages.pages.compactMap {
            URL(string: $0, relativeTo: baseUrl).map { Page(content: .url(url: $0)) }
        }
    }

    public func getImageRequest(url: String, context: PageContext?) async throws -> ImageRequestInfo {
        guard let url = URL(string: url) else { throw SourceError.message("INVALID_URL") }
        var headers = ["Accept": "image/*"]
        await helper.authorize(headers: &headers)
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
                        value: .text(.init(placeholder: "Suwayomi", defaultValue: name, autocorrectionDisabled: true))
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
                            placeholder: "http://127.0.0.1:4567",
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
                        notification: "login",
                        requires: "server",
                        refreshes: ["content", "filters"],
                        value: .login(.init(method: .basic))
                    ),
                ]))
            ),
        ]
    }

    public func handleBasicLogin(key _: String, username: String, password: String) async throws -> Bool {
        // Store credentials; GraphQL auth is applied on subsequent requests.
        await settings.set(username, forKey: "\(sourceKey).login.username")
        await settings.set(password, forKey: "\(sourceKey).login.password")
        await settings.set("logged_in", forKey: "\(sourceKey).login")
        return true
    }

    public func handleNotification(notification: String) async throws {
        switch notification {
        case "login":
            let isLoggedIn = await settings.getString("\(sourceKey).login") != nil
            if !isLoggedIn {
                await settings.removeObject(forKey: "\(sourceKey).cookie")
                await settings.removeObject(forKey: "\(sourceKey).token")
                await settings.removeObject(forKey: "\(sourceKey).refreshToken")
            }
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
