//
//  DownloadCache.swift
//  AidokuDownloads
//
//  Actor-owned filesystem cache (NOT MainActor).
//
//  Layout (identical to legacy Documents/Downloads/...):
//    Downloads/
//      sourceId/
//        mangaId/
//          chapterId/
//            ComicInfo.xml
//            001.png
//            ...
//          chapterId.cbz
//          cover.png
//

import Foundation

/// Cache of downloads directory contents on the filesystem.
public actor DownloadCache {
    public struct Directory: Sendable {
        public var url: URL
        public var subdirectories: [String: Directory]

        public init(url: URL, subdirectories: [String: Directory] = [:]) {
            self.url = url
            self.subdirectories = subdirectories
        }
    }

    public let rootURL: URL
    private var rootDirectory: Directory
    private var loaded = false

    public init(rootURL: URL) {
        self.rootURL = rootURL
        self.rootDirectory = Directory(url: rootURL)
        if !rootURL.downloads_exists {
            rootURL.downloads_createDirectory()
        }
    }

    // MARK: - Load / mutate index

    /// Rebuild the in-memory index from disk.
    public func reload() {
        var root = Directory(url: rootURL)
        for sourceDirectory in rootURL.downloads_contents where sourceDirectory.downloads_isDirectory {
            var sourceNode = Directory(url: sourceDirectory)
            for mangaDirectory in sourceDirectory.downloads_contents where mangaDirectory.downloads_isDirectory {
                var chapterDirectories: [String: Directory] = [:]
                for chapterFileOrDirectory in mangaDirectory.downloads_contents {
                    let key: String
                    if chapterFileOrDirectory.pathExtension.isEmpty {
                        key = chapterFileOrDirectory.lastPathComponent
                    } else {
                        key = chapterFileOrDirectory.deletingPathExtension().lastPathComponent
                    }
                    chapterDirectories[key] = Directory(url: chapterFileOrDirectory)
                }
                sourceNode.subdirectories[mangaDirectory.lastPathComponent] = Directory(
                    url: mangaDirectory,
                    subdirectories: chapterDirectories
                )
            }
            root.subdirectories[sourceDirectory.lastPathComponent] = sourceNode
        }
        rootDirectory = root
        loaded = true
    }

    private func ensureLoaded() {
        if !loaded { reload() }
    }

    public func add(chapter: DownloadChapterIdentifier) {
        ensureLoaded()
        let sourceKey = PathUtilities.directoryName(chapter.sourceKey)
        let mangaKey = PathUtilities.directoryName(chapter.mangaKey)
        let chapterKey = PathUtilities.directoryName(chapter.chapterKey)

        let sourceURL = directory(sourceKey: chapter.sourceKey)
        if rootDirectory.subdirectories[sourceKey] == nil {
            rootDirectory.subdirectories[sourceKey] = Directory(url: sourceURL)
        }
        if rootDirectory.subdirectories[sourceKey]?.subdirectories[mangaKey] == nil {
            rootDirectory.subdirectories[sourceKey]?.subdirectories[mangaKey] = Directory(
                url: sourceURL.appendingSafePathComponent(chapter.mangaKey)
            )
        }
        if rootDirectory.subdirectories[sourceKey]?.subdirectories[mangaKey]?.subdirectories[chapterKey] == nil {
            rootDirectory.subdirectories[sourceKey]?
                .subdirectories[mangaKey]?
                .subdirectories[chapterKey] = Directory(url: directory(for: chapter))
        }
    }

    public func remove(manga: DownloadMangaIdentifier) {
        ensureLoaded()
        rootDirectory.subdirectories[PathUtilities.directoryName(manga.sourceKey)]?
            .subdirectories[PathUtilities.directoryName(manga.mangaKey)] = nil
    }

    public func remove(chapter: DownloadChapterIdentifier) {
        ensureLoaded()
        rootDirectory.subdirectories[PathUtilities.directoryName(chapter.sourceKey)]?
            .subdirectories[PathUtilities.directoryName(chapter.mangaKey)]?
            .subdirectories[PathUtilities.directoryName(chapter.chapterKey)] = nil
    }

    public func removeAll() {
        rootURL.downloads_removeItem()
        rootURL.downloads_createDirectory()
        rootDirectory = Directory(url: rootURL)
        loaded = true
    }

    // MARK: - Queries

    public func isChapterDownloaded(identifier: DownloadChapterIdentifier) -> Bool {
        ensureLoaded()
        guard
            let sourceDirectory = rootDirectory.subdirectories[PathUtilities.directoryName(identifier.sourceKey)],
            let mangaDirectory = sourceDirectory.subdirectories[PathUtilities.directoryName(identifier.mangaKey)]
        else {
            return false
        }
        return mangaDirectory.subdirectories[PathUtilities.directoryName(identifier.chapterKey)] != nil
    }

    public func hasDownloadedChapter(from identifier: DownloadMangaIdentifier) -> Bool {
        ensureLoaded()
        guard
            let sourceDirectory = rootDirectory.subdirectories[PathUtilities.directoryName(identifier.sourceKey)],
            let mangaDirectory = sourceDirectory.subdirectories[PathUtilities.directoryName(identifier.mangaKey)]
        else {
            return false
        }
        return mangaDirectory.subdirectories.contains { !$0.value.url.lastPathComponent.hasPrefix(".tmp") }
    }

    // MARK: - Directory providers (path helpers; safe without load)

    public nonisolated func directory(sourceKey: String) -> URL {
        rootURL.appendingSafePathComponent(sourceKey)
    }

    public nonisolated func directory(for manga: DownloadMangaIdentifier) -> URL {
        rootURL
            .appendingSafePathComponent(manga.sourceKey)
            .appendingSafePathComponent(manga.mangaKey)
    }

    public nonisolated func directory(for chapter: DownloadChapterIdentifier) -> URL {
        rootURL
            .appendingSafePathComponent(chapter.sourceKey)
            .appendingSafePathComponent(chapter.mangaKey)
            .appendingSafePathComponent(chapter.chapterKey)
    }

    public nonisolated func tmpDirectory(for chapter: DownloadChapterIdentifier) -> URL {
        rootURL
            .appendingSafePathComponent(chapter.sourceKey)
            .appendingSafePathComponent(chapter.mangaKey)
            .appendingSafePathComponent(".tmp_\(PathUtilities.directoryName(chapter.chapterKey))")
    }

    public nonisolated func cbzURL(for chapter: DownloadChapterIdentifier) -> URL {
        directory(for: chapter).appendingPathExtension("cbz")
    }
}
