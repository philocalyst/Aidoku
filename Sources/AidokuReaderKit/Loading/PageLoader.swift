//
//  PageLoader.swift
//  AidokuReaderKit
//

import AidokuDomain
import Foundation

/// Errors raised while resolving chapter pages.
public enum PageLoaderError: Error, Sendable, Hashable {
    case chapterNotFound(ChapterID)
    case emptyChapter(ChapterID)
    case network(String)
    case decoding(String)
    case cancelled
    case underlying(String)
}

/// Abstraction for fetching page lists and individual page bytes.
///
/// Host apps implement this against downloads, sources, or local files.
/// `ReaderSession` only talks to this protocol — never to UI or networking directly.
public protocol PageLoader: Sendable {
    /// Fetch the ordered page list for a chapter.
    func loadPages(for chapterID: ChapterID) async throws -> [ReaderPage]

    /// Optional prefetch of a neighboring chapter. Default forwards to `loadPages`.
    func preloadPages(for chapterID: ChapterID) async throws -> [ReaderPage]

    /// Resolve raw image/text bytes for a single page (optional for hosts that
    /// render URLs directly). Default returns `nil`.
    func loadPageData(_ page: ReaderPage) async throws -> ReaderPageData?
}

public extension PageLoader {
    func preloadPages(for chapterID: ChapterID) async throws -> [ReaderPage] {
        try await loadPages(for: chapterID)
    }

    func loadPageData(_ page: ReaderPage) async throws -> ReaderPageData? {
        nil
    }
}

/// In-memory page loader used by tests and previews.
public struct StaticPageLoader: PageLoader {
    public var pagesByChapter: [ChapterID: [ReaderPage]]
    public var dataByPageID: [String: ReaderPageData]
    public var delayNanoseconds: UInt64

    public init(
        pagesByChapter: [ChapterID: [ReaderPage]] = [:],
        dataByPageID: [String: ReaderPageData] = [:],
        delayNanoseconds: UInt64 = 0
    ) {
        self.pagesByChapter = pagesByChapter
        self.dataByPageID = dataByPageID
        self.delayNanoseconds = delayNanoseconds
    }

    public func loadPages(for chapterID: ChapterID) async throws -> [ReaderPage] {
        if delayNanoseconds > 0 {
            try await Task.sleep(nanoseconds: delayNanoseconds)
        }
        guard let pages = pagesByChapter[chapterID] else {
            throw PageLoaderError.chapterNotFound(chapterID)
        }
        if pages.isEmpty {
            throw PageLoaderError.emptyChapter(chapterID)
        }
        return pages
    }

    public func loadPageData(_ page: ReaderPage) async throws -> ReaderPageData? {
        dataByPageID[page.id]
    }
}

/// Composes multiple loaders: first success wins (e.g. downloads then remote).
public struct FallbackPageLoader: PageLoader {
    private let loaders: [any PageLoader]

    public init(_ loaders: [any PageLoader]) {
        self.loaders = loaders
    }

    public func loadPages(for chapterID: ChapterID) async throws -> [ReaderPage] {
        var lastError: Error = PageLoaderError.chapterNotFound(chapterID)
        for loader in loaders {
            do {
                let pages = try await loader.loadPages(for: chapterID)
                if !pages.isEmpty { return pages }
                lastError = PageLoaderError.emptyChapter(chapterID)
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    public func preloadPages(for chapterID: ChapterID) async throws -> [ReaderPage] {
        try await loadPages(for: chapterID)
    }

    public func loadPageData(_ page: ReaderPage) async throws -> ReaderPageData? {
        for loader in loaders {
            if let data = try await loader.loadPageData(page) {
                return data
            }
        }
        return nil
    }
}
