//
//  LocalCatalog.swift
//  AidokuSources
//
//  Abstract local-file series store (no CoreData).
//

import Foundation

public struct LocalSeriesRecord: Hashable, Codable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var coverPath: String?
    public var chapters: [LocalChapterRecord]

    public init(id: String, title: String, coverPath: String? = nil, chapters: [LocalChapterRecord] = []) {
        self.id = id
        self.title = title
        self.coverPath = coverPath
        self.chapters = chapters
    }
}

public struct LocalChapterRecord: Hashable, Codable, Sendable, Identifiable {
    public var id: String
    public var title: String?
    public var chapterNumber: Float?
    public var volumeNumber: Float?
    public var filePath: String
    public var pagePaths: [String]

    public init(
        id: String,
        title: String? = nil,
        chapterNumber: Float? = nil,
        volumeNumber: Float? = nil,
        filePath: String,
        pagePaths: [String] = []
    ) {
        self.id = id
        self.title = title
        self.chapterNumber = chapterNumber
        self.volumeNumber = volumeNumber
        self.filePath = filePath
        self.pagePaths = pagePaths
    }
}

public protocol LocalCatalog: Sendable {
    func scan() async
    func fetchSeries(query: String?) async -> [MangaEntry]
    func fetchChapters(mangaId: String) async -> [ChapterEntry]
    func fetchPages(mangaId: String, chapterId: String) async -> [Page]
}

/// Simple in-memory catalog for tests and bootstrap.
public actor InMemoryLocalCatalog: LocalCatalog {
    private var series: [LocalSeriesRecord]
    public let sourceKey: String

    public init(series: [LocalSeriesRecord] = [], sourceKey: String = LocalSourceRunner.sourceKey) {
        self.series = series
        self.sourceKey = sourceKey
    }

    public func setSeries(_ series: [LocalSeriesRecord]) {
        self.series = series
    }

    public func scan() async {}

    public func fetchSeries(query: String?) async -> [MangaEntry] {
        let filtered: [LocalSeriesRecord]
        if let query, !query.isEmpty {
            filtered = series.filter { $0.title.localizedCaseInsensitiveContains(query) }
        } else {
            filtered = series
        }
        return filtered.map {
            MangaEntry(
                sourceKey: sourceKey,
                key: $0.id,
                title: $0.title,
                cover: $0.coverPath
            )
        }
    }

    public func fetchChapters(mangaId: String) async -> [ChapterEntry] {
        guard let s = series.first(where: { $0.id == mangaId }) else { return [] }
        return s.chapters.map {
            ChapterEntry(
                key: $0.id,
                title: $0.title,
                chapterNumber: $0.chapterNumber,
                volumeNumber: $0.volumeNumber
            )
        }
    }

    public func fetchPages(mangaId: String, chapterId: String) async -> [Page] {
        guard
            let s = series.first(where: { $0.id == mangaId }),
            let chapter = s.chapters.first(where: { $0.id == chapterId })
        else { return [] }

        return chapter.pagePaths.compactMap { path -> Page? in
            if path.hasPrefix("zip:"), let url = URL(string: path) {
                return Page(content: .zipFile(url: url, filePath: url.fragment ?? ""))
            }
            if let url = URL(string: path), url.scheme != nil {
                return Page(content: .url(url: url))
            }
            let fileURL = URL(fileURLWithPath: path)
            return Page(content: .url(url: fileURL))
        }
    }
}

/// File-system backed catalog that scans a directory for cbz/zip series folders.
public actor FileLocalCatalog: LocalCatalog {
    public let rootDirectory: URL
    public let sourceKey: String
    private var cache: [LocalSeriesRecord] = []
    private var scanned = false

    public static let allowedFileExtensions: Set<String> = ["cbz", "zip"]
    public static let allowedImageExtensions: Set<String> = ["jpg", "jpeg", "png", "webp", "gif", "heic", "avif"]

    public init(rootDirectory: URL, sourceKey: String = LocalSourceRunner.sourceKey) {
        self.rootDirectory = rootDirectory
        self.sourceKey = sourceKey
    }

    public func scan() async {
        rootDirectory.createDirectory()
        var result: [LocalSeriesRecord] = []

        let fm = FileManager.default
        guard let contents = try? fm.contentsOfDirectory(
            at: rootDirectory,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            cache = []
            scanned = true
            return
        }

        for item in contents {
            let isDir = (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
            if isDir {
                let chapters = scanChapters(in: item)
                let title = item.lastPathComponent
                result.append(LocalSeriesRecord(
                    id: title,
                    title: title,
                    coverPath: chapters.first.flatMap { firstImage(in: $0) },
                    chapters: chapters
                ))
            } else if Self.allowedFileExtensions.contains(item.pathExtension.lowercased()) {
                let base = item.deletingPathExtension().lastPathComponent
                let series = LocalFileNameParser.parseMangaSeries(from: base)
                let title = series.isEmpty ? base : series
                let chapterNum = LocalFileNameParser.getMangaChapterNumber(from: base)
                let volumeNum = LocalFileNameParser.getMangaVolumeNumber(from: base)
                let chapter = LocalChapterRecord(
                    id: item.lastPathComponent,
                    title: base,
                    chapterNumber: chapterNum,
                    volumeNumber: volumeNum,
                    filePath: item.path,
                    pagePaths: []
                )
                if let idx = result.firstIndex(where: { $0.id == title }) {
                    result[idx].chapters.append(chapter)
                } else {
                    result.append(LocalSeriesRecord(id: title, title: title, chapters: [chapter]))
                }
            }
        }
        cache = result
        scanned = true
    }

    public func fetchSeries(query: String?) async -> [MangaEntry] {
        if !scanned { await scan() }
        let filtered: [LocalSeriesRecord]
        if let query, !query.isEmpty {
            filtered = cache.filter { $0.title.localizedCaseInsensitiveContains(query) }
        } else {
            filtered = cache
        }
        return filtered.map {
            MangaEntry(sourceKey: sourceKey, key: $0.id, title: $0.title, cover: $0.coverPath)
        }
    }

    public func fetchChapters(mangaId: String) async -> [ChapterEntry] {
        if !scanned { await scan() }
        guard let s = cache.first(where: { $0.id == mangaId }) else { return [] }
        return s.chapters.enumerated().map { index, chapter in
            ChapterEntry(
                key: chapter.id,
                title: chapter.title,
                chapterNumber: chapter.chapterNumber ?? Float(index + 1),
                volumeNumber: chapter.volumeNumber
            )
        }
    }

    public func fetchPages(mangaId: String, chapterId: String) async -> [Page] {
        if !scanned { await scan() }
        guard
            let s = cache.first(where: { $0.id == mangaId }),
            let chapter = s.chapters.first(where: { $0.id == chapterId })
        else { return [] }

        let fileURL = URL(fileURLWithPath: chapter.filePath)
        if Self.allowedFileExtensions.contains(fileURL.pathExtension.lowercased()) {
            // Pages resolved as zip entries at read time by image layer.
            return [Page(content: .zipFile(url: fileURL, filePath: ""))]
        }
        return chapter.pagePaths.map { Page(content: .url(url: URL(fileURLWithPath: $0))) }
    }

    private func scanChapters(in directory: URL) -> [LocalChapterRecord] {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else { return [] }

        return files
            .filter { Self.allowedFileExtensions.contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            .map { file in
                let base = file.deletingPathExtension().lastPathComponent
                return LocalChapterRecord(
                    id: file.lastPathComponent,
                    title: base,
                    chapterNumber: LocalFileNameParser.getMangaChapterNumber(from: base),
                    volumeNumber: LocalFileNameParser.getMangaVolumeNumber(from: base),
                    filePath: file.path
                )
            }
    }

    private func firstImage(in chapter: LocalChapterRecord) -> String? {
        chapter.pagePaths.first
    }
}
