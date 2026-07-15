//
//  PageTrackingQueueTests.swift
//  AidokuTrackingTests
//

import AidokuDomain
import AidokuTracking
import XCTest

actor FailingPageTracker: PageTracker {
    let id = "page-fail"
    let name = "Failing Page Tracker"
    let iconName: String? = nil

    private var failUntil: Int
    private(set) var attemptCount = 0
    private(set) var successfulUpdates: [String] = []

    init(failUntil: Int = 2) {
        self.failUntil = failUntil
    }

    var isLoggedIn: Bool { get async { true } }

    func getTrackerInfo() async throws -> TrackerInfo {
        .init(supportedStatuses: [], scoreType: .tenPoint)
    }

    func register(trackId: String, highestChapterRead: Float?, earliestReadDate: Date?) async throws -> String? {
        nil
    }

    func update(trackId: String, update: TrackUpdate) async throws {}
    func getState(trackId: String) async throws -> TrackState { .init() }
    func getUrl(trackId: String) async -> URL? { nil }
    func search(for manga: TrackableManga, includeNsfw: Bool) async throws -> [TrackSearchItem] { [] }
    func search(title: String, includeNsfw: Bool) async throws -> [TrackSearchItem] { [] }
    func logout() async throws {}

    func setProgress(trackId: String, chapter: ChapterDTO, progress: ChapterReadProgress) async throws {
        attemptCount += 1
        if attemptCount <= failUntil {
            throw PageTrackTestError.temporaryFailure
        }
        successfulUpdates.append(chapter.id.chapterKey)
    }

    func getProgress(trackId: String, chapters: [ChapterDTO]) async throws -> [String: ChapterReadProgress] {
        [:]
    }
}

enum PageTrackTestError: Error {
    case temporaryFailure
}

final class PageTrackingQueueTests: XCTestCase {
    func testPageUpdatesRetryAndPersist() async throws {
        let tracker = FailingPageTracker(failUntil: 2)
        let store = InMemoryTrackStore()
        try await store.saveTrack(TrackItem(
            id: "track-1",
            trackerId: "page-fail",
            sourceId: "src",
            mangaId: "manga",
            title: "Test"
        ))

        let service = await TrackerService(
            trackers: [tracker],
            trackStore: store,
            history: EmptyHistoryProvider()
        )

        let chapter = ChapterDTO(
            id: ChapterID(sourceKey: "src", mangaKey: "manga", chapterKey: "ch-1"),
            chapterNumber: 1
        )
        let progress = ChapterReadProgress(completed: false, page: 3)

        // First attempt fails → stays pending
        await service.setProgress(sourceKey: "src", mangaKey: "manga", chapter: chapter, progress: progress)
        XCTAssertEqual(await tracker.attemptCount, 1)
        XCTAssertEqual(await service.pendingPageUpdateCount(), 1)

        // Second attempt fails → still pending
        await service.processPendingUpdates()
        XCTAssertEqual(await tracker.attemptCount, 2)
        XCTAssertEqual(await service.pendingPageUpdateCount(), 1)

        // Third attempt succeeds → queue drained
        await service.processPendingUpdates()
        XCTAssertEqual(await tracker.attemptCount, 3)
        XCTAssertEqual(await service.pendingPageUpdateCount(), 0)
        let successes = await tracker.successfulUpdates
        XCTAssertEqual(successes, ["ch-1"])
    }

    func testPageUpdatesDroppedAfterThreeFailures() async throws {
        let tracker = FailingPageTracker(failUntil: 100)
        let store = InMemoryTrackStore()
        try await store.saveTrack(TrackItem(
            id: "track-1",
            trackerId: "page-fail",
            sourceId: "src",
            mangaId: "manga"
        ))

        let service = await TrackerService(
            trackers: [tracker],
            trackStore: store
        )

        let chapter = ChapterDTO(
            id: ChapterID(sourceKey: "src", mangaKey: "manga", chapterKey: "ch-2"),
            chapterNumber: 2
        )

        await service.setProgress(
            sourceKey: "src",
            mangaKey: "manga",
            chapter: chapter,
            progress: .init(completed: true, page: 10)
        )
        // attempt 1 (failCount becomes 1)
        await service.processPendingUpdates() // attempt 2 (failCount 2)
        await service.processPendingUpdates() // attempt 3 (failCount 3 → dropped)

        XCTAssertEqual(await service.pendingPageUpdateCount(), 0)
        let successes = await tracker.successfulUpdates
        XCTAssertTrue(successes.isEmpty)
    }

    func testPageTrackingStatePersistsInStore() async throws {
        let tracker = FailingPageTracker(failUntil: 100)
        let store = InMemoryTrackStore()
        try await store.saveTrack(TrackItem(
            id: "track-1",
            trackerId: "page-fail",
            sourceId: "src",
            mangaId: "manga"
        ))

        let service = await TrackerService(trackers: [tracker], trackStore: store)
        let chapter = ChapterDTO(
            id: ChapterID(sourceKey: "src", mangaKey: "manga", chapterKey: "ch-3"),
            chapterNumber: 3
        )
        await service.setProgress(
            sourceKey: "src",
            mangaKey: "manga",
            chapter: chapter,
            progress: .init(completed: false, page: 1)
        )

        let state = await store.loadPageTrackingState()
        XCTAssertEqual(state.pendingPageUpdates.count, 1)
        XCTAssertEqual(state.pendingPageUpdates.first?.chapterKey, "ch-3")
        XCTAssertEqual(state.pendingPageUpdates.first?.progress.page, 1)
    }
}
