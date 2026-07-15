//
//  ChapterNavigatorTests.swift
//  AidokuReaderKitTests
//

import AidokuDomain
import AidokuReaderKit
import XCTest

final class ChapterNavigatorTests: XCTestCase {
    private func ch(_ key: String, number: Float?, volume: Float? = nil, scanlator: String? = nil, locked: Bool = false) -> ChapterDTO {
        ChapterDTO(
            id: ChapterID(sourceKey: "s", mangaKey: "m", chapterKey: key),
            title: key,
            chapterNumber: number,
            volumeNumber: volume,
            scanlator: scanlator,
            locked: locked
        )
    }

    func testNextChapterNewestFirst() {
        // Newest first: ch3, ch2, ch1
        let list = [ch("3", number: 3), ch("2", number: 2), ch("1", number: 1)]
        let result = ChapterNavigator.nextChapter(in: list, current: list[1]) // from ch2
        XCTAssertEqual(result.chapter?.id.chapterKey, "3")
    }

    func testPreviousChapterNewestFirst() {
        let list = [ch("3", number: 3), ch("2", number: 2), ch("1", number: 1)]
        let result = ChapterNavigator.previousChapter(in: list, current: list[1]) // from ch2
        XCTAssertEqual(result.chapter?.id.chapterKey, "1")
    }

    func testSkipDuplicates() {
        // Two scanlations of ch2, then ch1
        let list = [
            ch("2b", number: 2, scanlator: "B"),
            ch("2a", number: 2, scanlator: "A"),
            ch("1", number: 1, scanlator: "A"),
        ]
        let policy = ChapterNavigationPolicy(skipDuplicates: true, markDuplicates: true)
        // From ch1, next should be a ch2 (prefer matching scanlator A)
        let result = ChapterNavigator.nextChapter(
            in: list,
            current: list[2],
            policy: policy
        )
        XCTAssertEqual(result.chapter?.id.chapterKey, "2a")
    }

    func testAreDuplicates() {
        let a = ch("a", number: 5, volume: 1)
        let b = ch("b", number: 5, volume: 1)
        let c = ch("c", number: 6, volume: 1)
        XCTAssertTrue(ChapterNavigator.areDuplicates(a, b))
        XCTAssertFalse(ChapterNavigator.areDuplicates(a, c))
    }

    func testLockedChaptersSkipped() {
        let list = [
            ch("3", number: 3),
            ch("2", number: 2, locked: true),
            ch("1", number: 1),
        ]
        let result = ChapterNavigator.previousChapter(
            in: list,
            current: list[0], // from ch3, previous should skip locked ch2 → ch1
            isReadable: { !$0.locked }
        )
        XCTAssertEqual(result.chapter?.id.chapterKey, "1")
    }

    func testNoAdjacentReturnsNil() {
        let list = [ch("1", number: 1)]
        let next = ChapterNavigator.nextChapter(in: list, current: list[0])
        let prev = ChapterNavigator.previousChapter(in: list, current: list[0])
        XCTAssertNil(next.chapter)
        XCTAssertNil(prev.chapter)
    }
}
