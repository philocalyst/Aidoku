//
//  IdentifierTests.swift
//  AidokuDomainTests
//

import AidokuDomain
import XCTest

final class IdentifierTests: XCTestCase {
    func testMangaIDDescription() {
        let id = MangaID(sourceKey: "local", mangaKey: "series-1")
        XCTAssertEqual(id.description, "local.series-1")
        XCTAssertEqual(id.sourceID.rawValue, "local")
        XCTAssertEqual(id.sourceKey, "local")
    }

    func testChapterIDLinksManga() {
        let id = ChapterID(sourceKey: "komga", mangaKey: "m1", chapterKey: "c1")
        XCTAssertEqual(id.mangaID.mangaKey, "m1")
        XCTAssertEqual(id.description, "komga.m1.c1")
    }

    func testChapterIDFromMangaID() {
        let manga = MangaID(sourceKey: "s", mangaKey: "m")
        let chapter = ChapterID(mangaID: manga, chapterKey: "c")
        XCTAssertEqual(chapter.mangaID, manga)
    }

    func testSourceIDExpressibleByStringLiteral() {
        let id: SourceID = "local"
        XCTAssertEqual(id.rawValue, "local")
    }

    func testTrackerID() {
        let id: TrackerID = "anilist"
        XCTAssertEqual(id.description, "anilist")
    }

    func testCodableRoundTrip() throws {
        let original = ChapterID(sourceKey: "a", mangaKey: "b", chapterKey: "c")
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(ChapterID.self, from: data)
        XCTAssertEqual(original, decoded)
    }
}
