//
//  TrackerSyncTests.swift
//  AidokuTrackingTests
//
//  Port of AidokuTests/TrackerSyncTests for the AidokuTracking package.
//

import AidokuDomain
import AidokuTracking
import XCTest

// MARK: - Test double

actor TestableTracker: Tracker {
    let id = "test"
    let name = "Test"
    let iconName: String? = nil

    var lastReadChapter: Float?
    var lastReadVolume: Int?

    var isLoggedIn: Bool { get async { true } }

    func setLastReadChapter(_ chapter: Float?) {
        lastReadChapter = chapter
    }

    func setLastReadVolume(_ volume: Int?) {
        lastReadVolume = volume
    }

    func getTrackerInfo() async throws -> TrackerInfo {
        .init(supportedStatuses: [], scoreType: .tenPoint)
    }

    func register(trackId: String, highestChapterRead: Float?, earliestReadDate: Date?) async throws -> String? {
        nil
    }

    func update(trackId: String, update: TrackUpdate) async throws {}

    func getState(trackId: String) async throws -> TrackState {
        .init(
            score: nil,
            status: nil,
            lastReadChapter: lastReadChapter,
            lastReadVolume: lastReadVolume,
            totalChapters: nil,
            totalVolumes: nil,
            startReadDate: nil,
            finishReadDate: nil
        )
    }

    func getUrl(trackId: String) async -> URL? { nil }

    func search(for manga: TrackableManga, includeNsfw: Bool) async throws -> [TrackSearchItem] { [] }
    func search(title: String, includeNsfw: Bool) async throws -> [TrackSearchItem] { [] }

    func logout() async throws {}
}

// MARK: - Tests

final class TrackerSyncTests: XCTestCase {
    static let testId = "test"
    static let testManga = TrackableManga(sourceKey: "test", mangaKey: "test", title: "Test")
    static let testTrackItem = TrackItem(
        id: testId,
        trackerId: "test",
        sourceId: "test",
        mangaId: "test",
        title: nil,
        state: nil,
        chapterOffset: 0
    )

    private func makeService(tracker: TestableTracker) async -> TrackerService {
        await TrackerService(
            trackers: [tracker],
            trackStore: InMemoryTrackStore(),
            history: EmptyHistoryProvider(),
            settings: DefaultTrackingSettings()
        )
    }

    private func chapters(range: ClosedRange<Int>, volume: ((Int) -> Float?)? = nil) -> [ChapterDTO] {
        range.map { n in
            ChapterDTO(
                id: ChapterID(sourceKey: "test", mangaKey: "test", chapterKey: "\(n)"),
                title: "\(n)",
                chapterNumber: Float(n),
                volumeNumber: volume?(n)
            )
        }
    }

    func testChapterNumbers() async {
        let tracker = TestableTracker()
        await tracker.setLastReadChapter(5)
        let service = await makeService(tracker: tracker)

        let result = await service.getChaptersToSyncProgressFromTracker(
            tracker: tracker,
            trackItem: Self.testTrackItem,
            manga: Self.testManga,
            chapters: chapters(range: 1...10),
            currentHighestRead: 0
        )

        // chapters 1-5
        XCTAssertEqual(result.count, 5)
    }

    func testVolumeNumbers() async {
        let tracker = TestableTracker()
        await tracker.setLastReadChapter(2)
        await tracker.setLastReadVolume(1)
        let service = await makeService(tracker: tracker)

        let chapters = chapters(range: 1...10) { n in
            n <= 5 ? 1 : 2
        }

        var result = await service.getChaptersToSyncProgressFromTracker(
            tracker: tracker,
            trackItem: Self.testTrackItem,
            manga: Self.testManga,
            chapters: chapters,
            currentHighestRead: 0
        )

        // chapters 1-2, lastReadChapter should be prioritized
        XCTAssertEqual(result.count, 2)

        await tracker.setLastReadChapter(nil)

        result = await service.getChaptersToSyncProgressFromTracker(
            tracker: tracker,
            trackItem: Self.testTrackItem,
            manga: Self.testManga,
            chapters: chapters,
            currentHighestRead: 0
        )

        // chapters 1-5, lastReadVolume should match all chapters with volume 1
        XCTAssertEqual(result.count, 5)
    }

    func testChapterNumbersWithHistory() async {
        let tracker = TestableTracker()
        await tracker.setLastReadChapter(5)
        let service = await makeService(tracker: tracker)
        let chapters = chapters(range: 1...10)

        var result = await service.getChaptersToSyncProgressFromTracker(
            tracker: tracker,
            trackItem: Self.testTrackItem,
            manga: Self.testManga,
            chapters: chapters,
            currentHighestRead: 5
        )

        // highest read matches tracker last read, so no chapters to sync
        XCTAssertTrue(result.isEmpty)

        result = await service.getChaptersToSyncProgressFromTracker(
            tracker: tracker,
            trackItem: Self.testTrackItem,
            manga: Self.testManga,
            chapters: chapters,
            currentHighestRead: 4
        )

        // all matching chapters returned even if only one unread
        XCTAssertEqual(result.count, 5)
    }

    func testApplyChapterOffset() {
        let value = TrackerService.applyChapterOffset(to: 9, offset: 2, maxChapters: nil)
        XCTAssertEqual(value, 11)
    }

    func testApplyChapterOffsetNegative() {
        let value = TrackerService.applyChapterOffset(to: 4, offset: -10, maxChapters: nil)
        XCTAssertEqual(value, 0)
    }

    func testApplyChapterOffsetMaxClamp() {
        let value = TrackerService.applyChapterOffset(to: 9, offset: 5, maxChapters: 10)
        XCTAssertEqual(value, 10)
    }
}
