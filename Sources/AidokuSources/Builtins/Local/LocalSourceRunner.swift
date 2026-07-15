//
//  LocalSourceRunner.swift
//  AidokuSources
//

import Foundation

public struct LocalSourceRunner: SourceRunner {
    public static let sourceKey = "local"

    public let features = SourceFeatures(
        providesListings: true,
        providesHome: false,
        dynamicFilters: false,
        dynamicSettings: false,
        dynamicListings: false,
        processesPages: false,
        providesImageRequests: false,
        providesPageDescriptions: false,
        providesAlternateCovers: false,
        providesBaseUrl: false,
        handlesNotifications: false,
        handlesDeepLinks: false,
        handlesBasicLogin: false,
        handlesWebLogin: false
    )

    private let catalog: any LocalCatalog

    public init(catalog: any LocalCatalog) {
        self.catalog = catalog
    }

    public func getSearchMangaList(query: String?, page: Int, filters: [FilterValue]) async throws -> MangaPageResult {
        await catalog.scan()
        let manga = await catalog.fetchSeries(query: query)
        return MangaPageResult(entries: manga, hasNextPage: false)
    }

    public func getMangaUpdate(manga: MangaEntry, needsDetails: Bool, needsChapters: Bool) async throws -> MangaEntry {
        var manga = manga
        if needsChapters {
            manga.chapters = await catalog.fetchChapters(mangaId: manga.key)
        }
        return manga
    }

    public func getPageList(manga: MangaEntry, chapter: ChapterEntry) async throws -> [Page] {
        await catalog.fetchPages(mangaId: manga.key, chapterId: chapter.key)
    }

    public func getMangaList(listing: Listing, page: Int) async throws -> MangaPageResult {
        await catalog.scan()
        let manga = await catalog.fetchSeries(query: nil)
        return MangaPageResult(entries: manga, hasNextPage: false)
    }
}
