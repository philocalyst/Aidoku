//
//  SourcePageProvider.swift
//  AidokuServices
//
//  PageProvider for downloads that resolves pages through SourceService runners.
//

import AidokuDomain
import AidokuDownloads
import AidokuSources
import Foundation

/// Fetches chapter pages from installed source runners.
public struct SourcePageProvider: AidokuDownloads.PageProvider {
    private let sourceService: AidokuSources.SourceService

    public init(sourceService: AidokuSources.SourceService) {
        self.sourceService = sourceService
    }

    public func pages(for download: AidokuDownloads.Download) async throws -> [AidokuDownloads.DownloadPage] {
        let sourceKey = download.manga.sourceKey
        guard let installed = await sourceService.source(for: sourceKey) else {
            throw AidokuError.source("Source not installed: \(sourceKey)")
        }

        let mangaEntry = MangaEntry(
            sourceKey: sourceKey,
            key: download.manga.key,
            title: download.manga.title,
            cover: download.manga.cover
        )
        let chapterEntry = ChapterEntry(
            key: download.chapter.key,
            title: download.chapter.title,
            chapterNumber: download.chapter.chapterNumber,
            volumeNumber: download.chapter.volumeNumber,
            dateUploaded: download.chapter.dateUploaded
        )

        let pages = try await installed.runner.getPageList(manga: mangaEntry, chapter: chapterEntry)
        return pages.map { page in
            // `page.content` is AidokuSources.PageContent (not Domain.PageContent).
            let content: AidokuSources.PageContent = page.content
            switch content {
            case let .url(url, context):
                return AidokuDownloads.DownloadPage(
                    content: .remote(url: url, context: context?.values),
                    hasDescription: page.hasDescription,
                    description: page.description
                )
            case let .text(text):
                return AidokuDownloads.DownloadPage(content: .text(text), hasDescription: page.hasDescription, description: page.description)
            case let .imageData(data):
                return AidokuDownloads.DownloadPage(
                    content: .data(data, fileExtension: "png"),
                    hasDescription: page.hasDescription,
                    description: page.description
                )
            case let .zipFile(url, filePath):
                // Represent archive-hosted pages as remote-ish path keys for host-side expansion later.
                return AidokuDownloads.DownloadPage(
                    content: .text("zip:\(url.absoluteString)#\(filePath)"),
                    hasDescription: page.hasDescription,
                    description: page.description
                )
            }
        }
    }

    public func modifiedImageRequest(url: URL, context: [String: String]?) async -> URLRequest {
        // Prefer runner-provided image request when available.
        // Qualify `PageContext` — Domain aliases `PageContext` to `[String: String]`.
        let sourceKey = context?["sourceKey"]
        if let sourceKey, let installed = await sourceService.source(for: sourceKey) {
            let pageContext = AidokuSources.PageContext(values: context ?? [:])
            if let info = try? await installed.runner.getImageRequest(
                url: url.absoluteString,
                context: pageContext
            ) {
                return info.asURLRequest()
            }
        }
        return URLRequest(url: url)
    }

    public func processImageData(_ data: Data, url: URL, context: [String: String]?) async throws -> Data? {
        nil
    }
}
