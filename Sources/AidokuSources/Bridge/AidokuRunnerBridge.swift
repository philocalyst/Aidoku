//
//  AidokuRunnerBridge.swift
//  AidokuSources
//
//  Facade types matching how the app calls sources via AidokuRunner.
//  When AidokuRunner is linked, map these to/from AidokuRunner.Source.
//

import AidokuDomain
import Foundation

/// High-level facade used by the app shell to talk to an installed source.
/// Mirrors the surface of `AidokuRunner.Source` + Shared extensions.
public struct AidokuRunnerBridge: Sendable {
    public let source: InstalledSource

    public var id: String { source.id }
    public var key: String { source.key }
    public var name: String { source.name }
    public var version: Int { source.version }
    public var languages: [String] { source.languages }
    public var url: URL? { source.url }
    public var features: SourceFeatures { source.features }
    public var kind: SourceKind { source.kind }

    public init(source: InstalledSource) {
        self.source = source
    }

    // MARK: - Content API (matches app call sites)

    public func getSearchMangaList(
        query: String?,
        page: Int = 1,
        filters: [FilterValue] = []
    ) async throws -> MangaPageResult {
        try await source.runner.getSearchMangaList(query: query, page: page, filters: filters)
    }

    public func getMangaList(listing: Listing, page: Int = 1) async throws -> MangaPageResult {
        try await source.runner.getMangaList(listing: listing, page: page)
    }

    public func getMangaUpdate(
        manga: MangaEntry,
        needsDetails: Bool,
        needsChapters: Bool
    ) async throws -> MangaEntry {
        try await source.runner.getMangaUpdate(
            manga: manga,
            needsDetails: needsDetails,
            needsChapters: needsChapters
        )
    }

    public func getPageList(manga: MangaEntry, chapter: ChapterEntry) async throws -> [Page] {
        try await source.runner.getPageList(manga: manga, chapter: chapter)
    }

    public func getImageRequest(url: String, context: PageContext? = nil) async throws -> ImageRequestInfo {
        try await source.runner.getImageRequest(url: url, context: context)
    }

    public func getModifiedImageRequest(url: URL, context: PageContext? = nil) async -> URLRequest {
        do {
            let info = try await getImageRequest(url: url.absoluteString, context: context)
            return info.asURLRequest()
        } catch {
            return URLRequest(url: url)
        }
    }

    public func getSearchFilters() async throws -> [Filter] {
        try await source.runner.getSearchFilters()
    }

    public func getListings() async throws -> [Listing] {
        try await source.runner.getListings()
    }

    public func getSettings() async throws -> [Setting] {
        try await source.runner.getSettings()
    }

    public func getBaseUrl() async throws -> URL? {
        try await source.runner.getBaseUrl()
    }

    public func handleDeepLink(url: String) async throws -> DeepLinkResult? {
        try await source.runner.handleDeepLink(url: url)
    }

    public func handleNotification(notification: String) async throws {
        try await source.runner.handleNotification(notification: notification)
    }

    public func handleBasicLogin(key: String, username: String, password: String) async throws -> Bool {
        try await source.runner.handleBasicLogin(key: key, username: username, password: password)
    }

    // MARK: - Language selection (mirrors AidokuRunner.Source.getSelectedLanguages)

    public func getSelectedLanguages(settings: any SettingsStore) async -> [String] {
        if languages.count > 1 {
            if source.descriptor.config?.languageSelectType == .single {
                if let selected = await settings.getString("\(key).language") {
                    return [selected]
                }
                return []
            } else {
                return await settings.getStringArray("\(key).languages") ?? []
            }
        }
        return languages
    }

    // MARK: - Factories for builtins

    public static func local(catalog: any LocalCatalog = InMemoryLocalCatalog()) -> AidokuRunnerBridge {
        let runner = LocalSourceRunner(catalog: catalog)
        let descriptor = SourceDescriptor(
            id: LocalSourceRunner.sourceKey,
            name: "Local Files",
            version: 1,
            languages: ["multi"],
            kind: .custom,
            customConfig: .local,
            features: runner.features
        )
        return AidokuRunnerBridge(source: InstalledSource(descriptor: descriptor, runner: runner))
    }

    public static func komga(
        key: String,
        name: String,
        server: String,
        network: any NetworkClient = URLSessionNetworkClient(),
        settings: any SettingsStore
    ) -> AidokuRunnerBridge {
        let runner = KomgaSourceRunner(
            sourceKey: key,
            name: name,
            server: server,
            network: network,
            settings: settings
        )
        let descriptor = SourceDescriptor(
            id: key,
            name: name,
            languages: ["multi"],
            urls: URL(string: server).map { [$0] } ?? [],
            kind: .custom,
            customConfig: .komga(.init(key: key, name: name, server: server)),
            features: runner.features
        )
        return AidokuRunnerBridge(source: InstalledSource(descriptor: descriptor, runner: runner))
    }

    public static func kavita(
        key: String,
        name: String,
        server: String,
        network: any NetworkClient = URLSessionNetworkClient(),
        settings: any SettingsStore
    ) -> AidokuRunnerBridge {
        let runner = KavitaSourceRunner(
            sourceKey: key,
            name: name,
            server: server,
            network: network,
            settings: settings
        )
        let descriptor = SourceDescriptor(
            id: key,
            name: name,
            languages: ["multi"],
            urls: URL(string: server).map { [$0] } ?? [],
            kind: .custom,
            customConfig: .kavita(.init(key: key, name: name, server: server)),
            features: runner.features
        )
        return AidokuRunnerBridge(source: InstalledSource(descriptor: descriptor, runner: runner))
    }

    public static func suwayomi(
        key: String,
        name: String,
        server: String,
        network: any NetworkClient = URLSessionNetworkClient(),
        settings: any SettingsStore
    ) -> AidokuRunnerBridge {
        let runner = SuwayomiSourceRunner(
            sourceKey: key,
            name: name,
            server: server,
            network: network,
            settings: settings
        )
        let descriptor = SourceDescriptor(
            id: key,
            name: name,
            languages: ["multi"],
            urls: URL(string: server).map { [$0] } ?? [],
            kind: .custom,
            customConfig: .suwayomi(.init(key: key, name: name, server: server)),
            features: runner.features
        )
        return AidokuRunnerBridge(source: InstalledSource(descriptor: descriptor, runner: runner))
    }

    public static func from(config: CustomSourceConfig, network: any NetworkClient, settings: any SettingsStore) -> AidokuRunnerBridge {
        switch config {
        case .local, .demo:
            return .local()
        case let .komga(c):
            return .komga(key: c.key, name: c.name, server: c.server, network: network, settings: settings)
        case let .kavita(c):
            return .kavita(key: c.key, name: c.name, server: c.server, network: network, settings: settings)
        case let .suwayomi(c):
            return .suwayomi(key: c.key, name: c.name, server: c.server, network: network, settings: settings)
        }
    }
}

// MARK: - Mapping helpers toward AidokuDomain DTOs

public extension MangaEntry {
    func toMangaID() -> MangaID { id }

    func toMangaDTO() -> MangaDTO {
        MangaDTO(
            id: id,
            title: title,
            author: authors?.joined(separator: ", "),
            artist: artists?.joined(separator: ", "),
            description: description,
            tags: tags,
            coverURL: cover,
            url: url?.absoluteString,
            status: status,
            contentRating: contentRating,
            viewer: viewer ?? .unknown
        )
    }
}
