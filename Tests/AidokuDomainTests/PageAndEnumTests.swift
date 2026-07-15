//
//  PageAndEnumTests.swift
//  AidokuDomainTests
//

import AidokuDomain
import XCTest

final class PageAndEnumTests: XCTestCase {
    func testPageContentKinds() {
        let chapter = ChapterID(sourceKey: "s", mangaKey: "m", chapterKey: "c")
        let urlPage = PageDTO.imageURL(URL(string: "https://example.com/1.jpg")!, chapterID: chapter, index: 0)
        let textPage = PageDTO.text("# Hello", chapterID: chapter, index: 1)
        let zipPage = PageDTO.zipEntry(
            archiveURL: URL(fileURLWithPath: "/tmp/a.cbz"),
            filePath: "page.txt",
            chapterID: chapter,
            index: 2
        )
        let dataPage = PageDTO.data(Data([0xFF, 0xD8]), chapterID: chapter, index: 3)
        let b64 = PageDTO.base64("abc", chapterID: chapter, index: 4)

        XCTAssertFalse(urlPage.isTextPage)
        XCTAssertTrue(textPage.isTextPage)
        XCTAssertTrue(zipPage.isTextPage)
        XCTAssertFalse(dataPage.isTextPage)
        XCTAssertEqual(urlPage.key, "c|0")
        XCTAssertEqual(b64.content, .base64("abc"))
    }

    func testReadingModeHelpers() {
        XCTAssertTrue(ReadingMode.rtl.isPaged)
        XCTAssertTrue(ReadingMode.webtoon.isScroll)
        XCTAssertTrue(ReadingMode.rtl.isRightToLeft)
        XCTAssertEqual(ReadingMode(stringValue: "scroll"), .webtoon)
        XCTAssertEqual(ReadingMode.ltr.stringValue, "ltr")
        XCTAssertEqual(ReadingMode(rawValue: "rtl"), .rtl)
        XCTAssertEqual(ReadingMode(storageValue: 1), .rtl)
        XCTAssertEqual(ReadingMode.webtoon.storageValue, 4)
    }

    func testContentRatingString() {
        XCTAssertEqual(ContentRating(stringValue: "nsfw"), .nsfw)
        XCTAssertEqual(ContentRating.suggestive.stringValue, "suggestive")
    }

    func testPublishingStatusString() {
        XCTAssertEqual(PublishingStatus(stringValue: "hiatus"), .hiatus)
        XCTAssertEqual(PublishingStatus.completed.rawValue, 2)
    }

    func testSourceContentRating() {
        XCTAssertEqual(SourceContentRating(stringValue: "primarilyNsfw"), .primarilyNsfw)
        XCTAssertEqual(SourceContentRating.containsNsfw.rawValue, 1)
    }

    func testEditedKeysOptionSet() {
        var keys: EditedKeys = [.title, .cover]
        XCTAssertTrue(keys.contains(.title))
        keys.insert(.neverUpdate)
        XCTAssertTrue(keys.contains(.neverUpdate))
        XCTAssertEqual(EditedKeys.all.rawValue, (0...10).reduce(0) { $0 | (1 << $1) })
    }

    func testMangaMerge() {
        let base = MangaDTO(id: MangaID(sourceKey: "s", mangaKey: "m"), title: "Old", author: "A")
        let other = MangaDTO(id: base.id, title: "New", description: "Desc", tags: ["t"])
        let merged = base.merging(with: other)
        XCTAssertEqual(merged.title, "New")
        XCTAssertEqual(merged.author, "A")
        XCTAssertEqual(merged.description, "Desc")
        XCTAssertEqual(merged.tags, ["t"])
    }

    func testChapterDisplayComponents() {
        let ch = ChapterDTO(
            id: ChapterID(sourceKey: "s", mangaKey: "m", chapterKey: "c"),
            title: "Extra",
            chapterNumber: 3,
            volumeNumber: 1
        )
        let components = ch.displayComponents()
        XCTAssertEqual(components.volume, 1)
        XCTAssertEqual(components.chapter, 3)
        XCTAssertEqual(components.title, "Extra")

        let volumeOnly = ChapterDTO(
            id: ChapterID(sourceKey: "s", mangaKey: "m", chapterKey: "v"),
            volumeNumber: 2
        )
        let v = volumeOnly.displayComponents()
        XCTAssertEqual(v.volume, 2)
        XCTAssertNil(v.chapter)
    }
}
