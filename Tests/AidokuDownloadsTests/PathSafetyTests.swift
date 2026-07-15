//
//  PathSafetyTests.swift
//  AidokuDownloadsTests
//

import AidokuDownloads
import XCTest

final class PathSafetyTests: XCTestCase {
    func testDirectoryNameStripsTraversalAndSeparators() {
        XCTAssertEqual(PathUtilities.directoryName("../etc/passwd"), "..etcpasswd")
        XCTAssertEqual(PathUtilities.directoryName("source:id"), "sourceid")
        XCTAssertEqual(PathUtilities.directoryName("a/b"), "ab")
        XCTAssertEqual(PathUtilities.directoryName("normal-key_1"), "normal-key_1")
    }

    func testIsUnsafePathComponent() {
        XCTAssertTrue(PathUtilities.isUnsafePathComponent("../x"))
        XCTAssertTrue(PathUtilities.isUnsafePathComponent("a/b"))
        XCTAssertTrue(PathUtilities.isUnsafePathComponent("a:b"))
        XCTAssertFalse(PathUtilities.isUnsafePathComponent("safe-id"))
    }

    func testAppendSafePathComponentDoesNotEscapeRoot() {
        let root = URL(fileURLWithPath: "/tmp/aidoku-downloads-test", isDirectory: true)
        let escaped = root.appendingSafePathComponent("../../secret")
        XCTAssertEqual(escaped.lastPathComponent, "....secret")
        XCTAssertTrue(escaped.path.hasPrefix(root.path))
    }

    func testCachePathsSanitizeIdentifiers() async {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("AidokuDownloadsPathTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let cache = DownloadCache(rootURL: root)
        let chapter = DownloadChapterIdentifier(
            sourceKey: "src:evil",
            mangaKey: "../manga",
            chapterKey: "ch/1"
        )

        let dir = cache.directory(for: chapter)
        XCTAssertFalse(dir.path.contains(".."))
        XCTAssertFalse(dir.path.contains(":"))
        // Path components are sanitized individually.
        XCTAssertEqual(dir.lastPathComponent, "ch1")
        XCTAssertTrue(dir.path.hasPrefix(root.path))

        let tmp = cache.tmpDirectory(for: chapter)
        XCTAssertTrue(tmp.lastPathComponent.hasPrefix(".tmp_"))
        XCTAssertTrue(tmp.path.hasPrefix(root.path))
    }

    func testTmpAndFinalDoNotCollideAcrossKeys() async {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("AidokuDownloadsPathTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let cache = DownloadCache(rootURL: root)
        let a = DownloadChapterIdentifier(sourceKey: "s", mangaKey: "m", chapterKey: "1")
        let b = DownloadChapterIdentifier(sourceKey: "s", mangaKey: "m", chapterKey: "2")
        XCTAssertNotEqual(cache.directory(for: a), cache.directory(for: b))
        XCTAssertNotEqual(cache.tmpDirectory(for: a), cache.tmpDirectory(for: b))
    }
}
