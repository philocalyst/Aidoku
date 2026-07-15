//
//  SourceRunner.swift
//  AidokuSources
//
//  Protocol implemented by modern, legacy, and builtin source backends.
//

import AidokuDomain
import Foundation

public protocol SourceRunner: Sendable {
    var features: SourceFeatures { get }

    func getSearchMangaList(query: String?, page: Int, filters: [FilterValue]) async throws -> MangaPageResult
    func getMangaList(listing: Listing, page: Int) async throws -> MangaPageResult
    func getMangaUpdate(manga: MangaEntry, needsDetails: Bool, needsChapters: Bool) async throws -> MangaEntry
    func getPageList(manga: MangaEntry, chapter: ChapterEntry) async throws -> [Page]

    func getImageRequest(url: String, context: PageContext?) async throws -> ImageRequestInfo
    func getSearchFilters() async throws -> [Filter]
    func getListings() async throws -> [Listing]
    func getSettings() async throws -> [Setting]
    func getBaseUrl() async throws -> URL?

    func handleDeepLink(url: String) async throws -> DeepLinkResult?
    func handleNotification(notification: String) async throws
    func handleBasicLogin(key: String, username: String, password: String) async throws -> Bool
}

public extension SourceRunner {
    func getImageRequest(url: String, context: PageContext?) async throws -> ImageRequestInfo {
        guard let url = URL(string: url) else { throw SourceError.message("INVALID_URL") }
        return ImageRequestInfo(url: url)
    }

    func getSearchFilters() async throws -> [Filter] { [] }
    func getListings() async throws -> [Listing] { [] }
    func getSettings() async throws -> [Setting] { [] }
    func getBaseUrl() async throws -> URL? { nil }
    func handleDeepLink(url: String) async throws -> DeepLinkResult? { nil }
    func handleNotification(notification: String) async throws {}
    func handleBasicLogin(key: String, username: String, password: String) async throws -> Bool { false }

    func getMangaList(listing: Listing, page: Int) async throws -> MangaPageResult {
        throw SourceError.unimplemented
    }
}

/// Live installed source: descriptor + runner.
public struct InstalledSource: Sendable, Identifiable {
    public var descriptor: SourceDescriptor
    public var runner: any SourceRunner

    public var id: String { descriptor.id }
    public var key: String { descriptor.key }
    public var name: String { descriptor.name }
    public var version: Int { descriptor.version }
    public var languages: [String] { descriptor.languages }
    public var url: URL? { descriptor.url }
    public var kind: SourceKind { descriptor.kind }
    public var features: SourceFeatures { descriptor.features }
    public var customConfig: CustomSourceConfig? { descriptor.customConfig }

    public init(descriptor: SourceDescriptor, runner: any SourceRunner) {
        self.descriptor = descriptor
        self.runner = runner
    }
}

/// Immutable view of SourceService state for UI binding.
public struct SourceServiceSnapshot: Sendable, Equatable {
    public var sources: [SourceDescriptor]
    public var pinnedIDs: [String]
    public var sourceLists: [SourceList]
    public var sourceListURLs: [URL]
    public var sourceListLanguages: Set<String>

    public init(
        sources: [SourceDescriptor] = [],
        pinnedIDs: [String] = [],
        sourceLists: [SourceList] = [],
        sourceListURLs: [URL] = [],
        sourceListLanguages: Set<String> = []
    ) {
        self.sources = sources
        self.pinnedIDs = pinnedIDs
        self.sourceLists = sourceLists
        self.sourceListURLs = sourceListURLs
        self.sourceListLanguages = sourceListLanguages
    }

    public var pinnedSources: [SourceDescriptor] {
        pinnedIDs.compactMap { id in sources.first { $0.id == id } }
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.sources.map(\.id) == rhs.sources.map(\.id)
            && lhs.pinnedIDs == rhs.pinnedIDs
            && lhs.sourceListURLs == rhs.sourceListURLs
            && lhs.sourceListLanguages == rhs.sourceListLanguages
            && lhs.sourceLists.map(\.name) == rhs.sourceLists.map(\.name)
    }
}
