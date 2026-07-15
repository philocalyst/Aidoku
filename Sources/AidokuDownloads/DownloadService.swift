//
//  DownloadService.swift
//  AidokuDownloads
//
//  Global actor service managing chapter downloads.
//
//  File Structure:
//    Downloads/
//      sourceId/
//        mangaId/
//          chapterId/
//            ComicInfo.xml
//            001.png
//            ...
//

import AidokuDomain
import Foundation

// Prefer this module's download models over Domain's lighter DTOs with the same names.
// (Domain also defines `Download`, `DownloadStatus`, `DownloadedMangaInfo`, etc.)

/// Top-level download service (actor). Replaces the legacy `DownloadManager`.
public actor DownloadService {
    public static let defaultDirectoryName = "Downloads"

    public let directory: URL
    public let cache: DownloadCache
    public let eventHub: DownloadEventHub

    private let queue: DownloadQueue
    private var configuration: DownloadConfiguration

    private var downloadedMangaCache: [DownloadedMangaInfo] = []
    private var lastCacheUpdate: Date = .distantPast
    private let cacheValidityDuration: TimeInterval = 60

    public init(
        directory: URL? = nil,
        pageProvider: any PageProvider,
        httpClient: any HTTPClient = URLSessionHTTPClient(),
        archiveWriter: any ArchiveWriter = NoOpArchiveWriter(),
        queueStateStore: any QueueStateStore = InMemoryQueueStateStore(),
        backgroundScheduler: any BackgroundScheduler = NoOpBackgroundScheduler(),
        eventHub: DownloadEventHub = DownloadEventHub(),
        configuration: DownloadConfiguration = .default
    ) {
        let root = directory ?? FileManager.default.downloads_documentDirectory
            .appendingPathComponent(Self.defaultDirectoryName, isDirectory: true)
        self.directory = root
        self.eventHub = eventHub
        self.configuration = configuration
        let cache = DownloadCache(rootURL: root)
        self.cache = cache
        self.queue = DownloadQueue(
            cache: cache,
            pageProvider: pageProvider,
            httpClient: httpClient,
            archiveWriter: archiveWriter,
            queueStateStore: queueStateStore,
            eventHub: eventHub,
            backgroundScheduler: backgroundScheduler,
            configuration: configuration
        )
        if !root.downloads_exists {
            root.downloads_createDirectory()
        }
    }

    // Convenience init that wires onCompletion to invalidate the UI cache.
    public func prepare() async {
        await queue.setOnCompletion { [weak self] in
            Task { await self?.invalidateDownloadedMangaCache() }
        }
    }

    public func updateConfiguration(_ configuration: DownloadConfiguration) async {
        self.configuration = configuration
        await queue.updateConfiguration(configuration)
    }

    public func events() async -> AsyncStream<DownloadEvent> {
        await eventHub.subscribe()
    }

    // MARK: - Queue state

    public func loadQueueState() async {
        await queue.loadQueueState()
    }

    public func hasQueuedDownloads() async -> Bool {
        await queue.hasQueuedDownloads()
    }

    public func getDownloadQueue() async -> [String: [Download]] {
        await queue.currentQueue()
    }

    public func isQueuePaused() async -> Bool {
        // `||`/`&&` use autoclosures; `await` cannot appear inside them.
        let paused = await queue.isPaused()
        if paused { return true }
        let running = await queue.isRunning()
        return !running
    }

    public func waitUntilIdle() async {
        await queue.waitUntilIdle()
    }

    // MARK: - Status

    public func isChapterDownloaded(chapter: DownloadChapterIdentifier) async -> Bool {
        await cache.isChapterDownloaded(identifier: chapter)
    }

    public func hasDownloadedChapter(from identifier: DownloadMangaIdentifier) async -> Bool {
        await cache.hasDownloadedChapter(from: identifier)
    }

    public func downloadsCount(for identifier: DownloadMangaIdentifier) -> Int {
        cache.directory(for: identifier)
            .downloads_contents
            .filter { ($0.downloads_isDirectory || $0.pathExtension == "cbz") && !$0.lastPathComponent.hasPrefix(".tmp") }
            .count
    }

    public nonisolated func getDownloadStatus(for chapter: DownloadChapterIdentifier) -> DownloadStatus {
        let chapterDirectory = cache.directory(for: chapter)
        if chapterDirectory.downloads_exists || chapterDirectory.appendingPathExtension("cbz").downloads_exists {
            return .finished
        } else if cache.tmpDirectory(for: chapter).downloads_exists {
            return .queued
        } else {
            return .none
        }
    }

    // MARK: - Pages

    public static let allowedImageExtensions: Set<String> = [
        "jpg", "jpeg", "png", "webp", "gif", "heic", "avif"
    ]
    public static let allowedTextExtensions: Set<String> = ["txt", "md"]

    public func getDownloadedPages(for chapter: DownloadChapterIdentifier) async -> [DownloadPage] {
        let directory = cache.directory(for: chapter)
        let archiveURL = directory.appendingPathExtension("cbz")

        // CBZ reading requires host-side ZIP support; return empty for archive-only here.
        // Directory form is fully supported.
        if archiveURL.downloads_exists && !directory.downloads_exists {
            return []
        }

        var descriptionFiles: [URL] = []

        var pages: [DownloadPage] = directory.downloads_contents
            .sorted {
                $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending
            }
            .compactMap { url -> DownloadPage? in
                guard !url.lastPathComponent.hasPrefix(".") else { return nil }
                if Self.allowedTextExtensions.contains(url.pathExtension) {
                    if url.lastPathComponent.hasSuffix("desc.txt") {
                        descriptionFiles.append(url)
                        return nil
                    }
                    guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
                    return DownloadPage(content: .text(text))
                } else if Self.allowedImageExtensions.contains(url.pathExtension) {
                    guard let data = try? Data(contentsOf: url) else { return nil }
                    return DownloadPage(content: .data(data, fileExtension: url.pathExtension))
                } else {
                    return nil
                }
            }

        for descriptionFile in descriptionFiles {
            guard
                let index = descriptionFile
                    .deletingPathExtension()
                    .lastPathComponent
                    .split(separator: ".", maxSplits: 1)
                    .first
                    .flatMap({ Int($0) }),
                index > 0,
                index <= pages.count
            else { continue }
            pages[index - 1].hasDescription = true
            pages[index - 1].description = try? String(contentsOf: descriptionFile, encoding: .utf8)
        }

        return pages
    }

    public func getCompressedFile(for chapter: DownloadChapterIdentifier, writer: any ArchiveWriter) throws -> URL? {
        let chapterDirectory = cache.directory(for: chapter)
        let chapterFile = chapterDirectory.appendingPathExtension("cbz")
        if chapterFile.downloads_exists {
            return chapterFile
        }
        guard chapterDirectory.downloads_exists else { return nil }
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent(chapterFile.lastPathComponent)
        try writer.zipItem(at: chapterDirectory, to: tmp)
        return tmp
    }

    // MARK: - Enqueue

    public func download(manga: DownloadManga, chapters: [DownloadChapter]) async -> [Download] {
        let downloads = await queue.add(chapters: chapters, manga: manga, autoStart: true)
        invalidateDownloadedMangaCache()
        return downloads
    }

    // MARK: - Delete

    public func delete(chapters: [DownloadChapterIdentifier]) async {
        for chapter in chapters {
            let directory = cache.directory(for: chapter)
            let archiveURL = directory.appendingPathExtension("cbz")
            if directory.downloads_exists || archiveURL.downloads_exists {
                directory.downloads_removeItem()
                archiveURL.downloads_removeItem()
                await cache.remove(chapter: chapter)

                let manga = chapter.mangaIdentifier
                let hasRemainingChapters = cache.directory(for: manga)
                    .downloads_contents
                    .contains {
                        ($0.downloads_isDirectory || $0.pathExtension == "cbz") && !$0.lastPathComponent.hasPrefix(".tmp")
                    }
                if !hasRemainingChapters {
                    await deleteChapters(for: manga)
                }
            }
        }
        invalidateDownloadedMangaCache()
    }

    public func deleteChapters(for manga: DownloadMangaIdentifier) async {
        await queue.cancelDownloads(for: manga)
        cache.directory(for: manga).downloads_removeItem()
        await cache.remove(manga: manga)

        let sourceDirectory = cache.directory(sourceKey: manga.sourceKey)
        if sourceDirectory.downloads_contents.isEmpty {
            sourceDirectory.downloads_removeItem()
        }
        invalidateDownloadedMangaCache()
    }

    public func deleteAll() async {
        await cache.removeAll()
        invalidateDownloadedMangaCache()
    }

    // MARK: - Queue control

    public func pauseDownloads() async {
        await queue.pause()
        invalidateDownloadedMangaCache()
    }

    public func resumeDownloads() async {
        await queue.resume()
        invalidateDownloadedMangaCache()
    }

    public func cancelDownload(for chapter: DownloadChapterIdentifier) async {
        await queue.cancelDownload(for: chapter)
        invalidateDownloadedMangaCache()
    }

    public func cancelDownloads(for chapters: [DownloadChapterIdentifier] = []) async {
        if chapters.isEmpty {
            await queue.cancelAll()
        } else {
            await queue.cancelDownloads(for: chapters)
        }
        invalidateDownloadedMangaCache()
    }

    public func onProgress(
        for chapter: DownloadChapterIdentifier,
        block: @escaping @Sendable (Int, Int) -> Void
    ) async {
        await queue.onProgress(for: chapter, block: block)
    }

    public func removeProgressBlock(for chapter: DownloadChapterIdentifier) async {
        await queue.removeProgressBlock(for: chapter)
    }

    // MARK: - UI listing

    public func getAllDownloadedManga() async -> [DownloadedMangaInfo] {
        let now = Date()
        if now.timeIntervalSince(lastCacheUpdate) < cacheValidityDuration {
            return downloadedMangaCache
        }

        var downloadedManga: [DownloadedMangaInfo] = []
        guard directory.downloads_exists else {
            downloadedMangaCache = []
            lastCacheUpdate = now
            return []
        }

        for sourceDirectory in directory.downloads_contents where sourceDirectory.downloads_isDirectory {
            let sourceId = sourceDirectory.lastPathComponent
            for mangaDirectory in sourceDirectory.downloads_contents where mangaDirectory.downloads_isDirectory {
                let mangaId = mangaDirectory.lastPathComponent
                let chapterEntries = mangaDirectory.downloads_contents.filter {
                    ($0.downloads_isDirectory || $0.pathExtension == "cbz") && !$0.lastPathComponent.hasPrefix(".tmp")
                }
                guard !chapterEntries.isEmpty else { continue }

                let totalSize = await calculateDirectorySize(mangaDirectory)
                let coverURL = mangaDirectory.appendingPathComponent("cover.png")
                let info = DownloadedMangaInfo(
                    sourceId: sourceId,
                    mangaId: mangaId,
                    directoryMangaId: mangaId,
                    title: nil,
                    coverUrl: coverURL.downloads_exists ? coverURL.absoluteString : nil,
                    totalSize: totalSize,
                    chapterCount: chapterEntries.count,
                    isInLibrary: false
                )
                downloadedManga.append(info)
            }
        }

        downloadedManga.sort { lhs, rhs in
            if lhs.sourceId != rhs.sourceId {
                return lhs.sourceId < rhs.sourceId
            }
            return lhs.displayTitle.localizedCaseInsensitiveCompare(rhs.displayTitle) == .orderedAscending
        }

        downloadedMangaCache = downloadedManga
        lastCacheUpdate = now
        return downloadedManga
    }

    public func getDownloadedChapters(for identifier: DownloadMangaIdentifier) async -> [DownloadedChapterInfo] {
        let mangaDirectory = cache.directory(for: identifier)
        guard mangaDirectory.downloads_exists else { return [] }

        let chapterDirectories = mangaDirectory.downloads_contents.filter {
            ($0.downloads_isDirectory || $0.pathExtension == "cbz") && !$0.lastPathComponent.hasPrefix(".tmp")
        }

        var chapters: [DownloadedChapterInfo] = []
        for chapterDirectory in chapterDirectories {
            let chapterId = chapterDirectory.deletingPathExtension().lastPathComponent
            let size = await calculateDirectorySize(chapterDirectory)
            let attributes = try? FileManager.default.attributesOfItem(atPath: chapterDirectory.path)
            let downloadDate = attributes?[.creationDate] as? Date
            chapters.append(
                DownloadedChapterInfo(
                    chapterId: chapterId,
                    size: size,
                    downloadDate: downloadDate
                )
            )
        }

        chapters.sort { lhs, rhs in
            if let lhsNum = Double(lhs.chapterId), let rhsNum = Double(rhs.chapterId) {
                return lhsNum < rhsNum
            }
            return lhs.chapterId.localizedStandardCompare(rhs.chapterId) == .orderedAscending
        }
        return chapters
    }

    public func getFormattedTotalDownloadedSize() async -> String {
        let totalSize = directory.downloads_exists ? await calculateDirectorySize(directory) : Int64(0)
        return ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file)
    }

    // MARK: - Internals

    private func invalidateDownloadedMangaCache() {
        lastCacheUpdate = .distantPast
    }

    private func calculateDirectorySize(_ directory: URL) async -> Int64 {
        guard directory.downloads_exists else { return 0 }
        // `Task.detached` body is still an async context; NSEnumerator.for-in
        // (`makeIterator`) is unavailable there, so size work is fully sync.
        return await Task.detached(priority: .utility) {
            Self.directorySizeSync(directory)
        }.value
    }

    /// Synchronous directory size walk. Must stay non-async so `FileManager`
    /// directory enumerators can be iterated safely.
    private nonisolated static func directorySizeSync(_ directory: URL) -> Int64 {
        var totalSize: Int64 = 0
        if directory.downloads_isDirectory {
            if let enumerator = FileManager.default.enumerator(
                at: directory,
                includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey],
                options: [.skipsHiddenFiles]
            ) {
                // Prefer nextObject over for-in so this stays valid if ever
                // inlined into an async context again.
                while let fileURL = enumerator.nextObject() as? URL {
                    guard
                        let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
                        values.isRegularFile == true
                    else { continue }
                    totalSize += Int64(values.fileSize ?? 0)
                }
            }
        } else if
            let values = try? directory.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
            values.isRegularFile == true
        {
            totalSize = Int64(values.fileSize ?? 0)
        }
        return totalSize
    }
}
