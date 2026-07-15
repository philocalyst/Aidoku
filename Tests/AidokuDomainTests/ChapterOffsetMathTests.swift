//
//  ChapterOffsetMathTests.swift
//  AidokuDomainTests
//

import AidokuDomain
import XCTest

final class ChapterOffsetMathTests: XCTestCase {
    func testTrackerChapterAppliesOffset() {
        XCTAssertEqual(
            ChapterOffsetMath.trackerChapter(localChapter: 10, offset: 2),
            12
        )
        XCTAssertEqual(
            ChapterOffsetMath.trackerChapter(localChapter: 10, offset: -3),
            7
        )
        XCTAssertNil(ChapterOffsetMath.trackerChapter(localChapter: nil, offset: 1))
    }

    func testLocalChapterInverse() {
        XCTAssertEqual(
            ChapterOffsetMath.localChapter(trackerChapter: 12, offset: 2),
            10
        )
    }

    func testProgressValuePrefersChapterInDefaultMode() {
        XCTAssertEqual(
            ChapterOffsetMath.progressValue(chapter: 5, volume: 2, mode: .default),
            5
        )
        XCTAssertEqual(
            ChapterOffsetMath.progressValue(chapter: nil, volume: 2, mode: .default),
            2
        )
        XCTAssertEqual(
            ChapterOffsetMath.progressValue(chapter: 5, volume: 2, mode: .volumeNumber),
            2
        )
    }

    func testApplyChapterOffsetClampsFloor() {
        XCTAssertEqual(
            ChapterOffsetMath.applyChapterOffset(to: 4, offset: -10, maxChapters: nil),
            0
        )
    }

    func testApplyChapterOffsetClampsMax() {
        XCTAssertEqual(
            ChapterOffsetMath.applyChapterOffset(to: 9, offset: 5, maxChapters: 10),
            10
        )
    }

    func testApplyChapterOffsetPositive() {
        XCTAssertEqual(
            ChapterOffsetMath.applyChapterOffset(to: 9, offset: 2, maxChapters: nil),
            11
        )
    }

    func testTrackerProgressCombinesModeAndOffset() {
        XCTAssertEqual(
            ChapterOffsetMath.trackerProgress(
                chapter: 5,
                volume: 2,
                offset: 1,
                mode: .default,
                maxChapters: nil
            ),
            6
        )
        XCTAssertEqual(
            ChapterOffsetMath.trackerProgress(
                chapter: 5,
                volume: 2,
                offset: 1,
                mode: .volumeNumber,
                maxChapters: nil
            ),
            3
        )
    }
}
