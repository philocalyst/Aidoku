//
//  DownloadCacheTests.swift
//  AidokuDownloadsTests
//

import AidokuDownloads
import XCTest

final class DownloadCacheTests: XCTestCase {
    func testAddAndQueryChapter() async {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("AidokuDownloadsCache-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let cache = DownloadCache(rootURL: root)
        let chapter = DownloadChapterIdentifier(sourceKey: "local", mangaKey: "m1", chapterKey: "c1")

        // Simulate a finished download on disk then add to index.
        let dir = cache.directory(for: chapter)
        dir.downloads_createDirectory()
        try? Data([0]).write(to: dir.appendingPathComponent("001.png"))

        await cache.add(chapter: chapter)
        let downloaded = await cache.isChapterDownloaded(identifier: chapter)
        XCTAssertTrue(downloaded)

        let hasAny = await cache.hasDownloadedChapter(from: chapter.mangaIdentifier)
        XCTAssertTrue(hasAny)

        await cache.remove(chapter: chapter)
        let after = await cache.isChapterDownloaded(identifier: chapter)
        XCTAssertFalse(after)
    }

    func testReloadScansFilesystemIncludingCBZ() async {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("AidokuDownloadsCache-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let cache = DownloadCache(rootURL: root)
        let chapter = DownloadChapterIdentifier(sourceKey: "s", mangaKey: "m", chapterKey: "ch")
        let cbz = cache.cbzURL(for: chapter)
        cbz.deletingLastPathComponent().downloads_createDirectory()
        try? Data([0, 1, 2]).write(to: cbz)

        await cache.reload()
        let downloaded = await cache.isChapterDownloaded(identifier: chapter)
        XCTAssertTrue(downloaded)
    }
}
