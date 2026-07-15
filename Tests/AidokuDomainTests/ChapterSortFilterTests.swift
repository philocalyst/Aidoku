//
//  ChapterSortFilterTests.swift
//  AidokuDomainTests
//

import AidokuDomain
import XCTest

final class ChapterSortFilterTests: XCTestCase {
    private let manga = MangaID(sourceKey: "s", mangaKey: "m")

    private func chapter(
        key: String,
        number: Float? = nil,
        date: Date? = nil,
        locked: Bool = false,
        language: String = "en",
        scanlators: [String] = [],
        order: Int = 0
    ) -> ChapterDTO {
        ChapterDTO(
            id: ChapterID(mangaID: manga, chapterKey: key),
            chapterNumber: number,
            language: language,
            scanlators: scanlators,
            dateUploaded: date,
            sourceOrder: order,
            locked: locked
        )
    }

    func testSortByChapterNumber() {
        let chapters = [
            chapter(key: "a", number: 3),
            chapter(key: "b", number: 1),
            chapter(key: "c", number: 2),
        ]
        let desc = ChapterSort.sort(chapters, by: .chapter, ascending: false)
        XCTAssertEqual(desc.map(\.chapterKey), ["a", "c", "b"])
        let asc = ChapterSort.sort(chapters, by: .chapter, ascending: true)
        XCTAssertEqual(asc.map(\.chapterKey), ["b", "c", "a"])
    }

    func testSortBySourceOrderReverses() {
        let chapters = [
            chapter(key: "a", order: 0),
            chapter(key: "b", order: 1),
            chapter(key: "c", order: 2),
        ]
        let reversed = ChapterSort.sort(chapters, by: .sourceOrder, ascending: true)
        XCTAssertEqual(reversed.map(\.chapterKey), ["c", "b", "a"])
    }

    func testSortByUploadDate() {
        let d1 = Date(timeIntervalSince1970: 1000)
        let d2 = Date(timeIntervalSince1970: 2000)
        let d3 = Date(timeIntervalSince1970: 3000)
        let chapters = [
            chapter(key: "a", date: d2),
            chapter(key: "b", date: d1),
            chapter(key: "c", date: d3),
        ]
        let sorted = ChapterSort.sort(chapters, by: .uploadDate, ascending: true)
        XCTAssertEqual(sorted.map(\.chapterKey), ["b", "a", "c"])
    }

    func testFilterLocked() {
        let chapters = [
            chapter(key: "a", locked: true),
            chapter(key: "b", locked: false),
            chapter(key: "c", locked: true),
        ]
        let onlyLocked = ChapterFilter.filter(
            chapters,
            options: [.init(type: .locked, exclude: false)],
            context: .init()
        )
        XCTAssertEqual(onlyLocked.map(\.chapterKey), ["a", "c"])

        let unlocked = ChapterFilter.filter(
            chapters,
            options: [.init(type: .locked, exclude: true)],
            context: .init()
        )
        XCTAssertEqual(unlocked.map(\.chapterKey), ["b"])
    }

    func testFilterUnreadAndDownloaded() {
        let chapters = [
            chapter(key: "a"),
            chapter(key: "b"),
            chapter(key: "c"),
        ]
        let context = ChapterFilter.Context(
            downloadedKeys: ["a", "c"],
            completedKeys: ["b"]
        )
        let unread = ChapterFilter.filter(
            chapters,
            options: [.init(type: .unread)],
            context: context
        )
        XCTAssertEqual(Set(unread.map(\.chapterKey)), ["a", "c"])

        let downloaded = ChapterFilter.filter(
            chapters,
            options: [.init(type: .downloaded)],
            context: context
        )
        XCTAssertEqual(Set(downloaded.map(\.chapterKey)), ["a", "c"])
    }

    func testFilterLanguageAndScanlator() {
        let chapters = [
            chapter(key: "a", language: "en", scanlators: ["Group A"]),
            chapter(key: "b", language: "ja", scanlators: ["Group B"]),
            chapter(key: "c", language: "en", scanlators: []),
        ]
        let filtered = ChapterFilter.filter(
            chapters,
            options: [],
            context: .init(language: "en", scanlators: ["Group A", ""])
        )
        XCTAssertEqual(Set(filtered.map(\.chapterKey)), ["a", "c"])
    }

    func testPackUnpackFlags() {
        let filters: [ChapterFilterOption] = [
            .init(type: .downloaded, exclude: true),
            .init(type: .unread, exclude: false),
        ]
        let flags = ChapterFilter.packFlags(sort: .chapter, ascending: true, filters: filters)
        let (option, ascending) = ChapterFilter.unpackSort(flags: flags)
        XCTAssertEqual(option, .chapter)
        XCTAssertTrue(ascending)
        let parsed = ChapterFilterOption.parseOptions(flags: flags)
        XCTAssertEqual(parsed.count, 2)
        XCTAssertTrue(parsed.contains { $0.type == .downloaded && $0.exclude })
        XCTAssertTrue(parsed.contains { $0.type == .unread && !$0.exclude })
    }

    func testChapterSortOptionFromFlags() {
        XCTAssertEqual(ChapterSortOption(flags: 0), .sourceOrder)
        XCTAssertEqual(ChapterSortOption(flags: 0b0010), .chapter)
        XCTAssertEqual(ChapterSortOption(flags: 0b0100), .uploadDate)
    }
}
