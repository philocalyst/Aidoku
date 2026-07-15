//
//  TrackStore.swift
//  AidokuTracking
//

import Foundation

/// Persistence for track links and page-tracking queue state.
public protocol TrackStore: Sendable {
    func tracks(sourceKey: String, mangaKey: String) async -> [TrackItem]
    func tracks(trackerId: String) async -> [TrackItem]
    func hasTrack(sourceKey: String, mangaKey: String) async -> Bool
    func saveTrack(_ item: TrackItem) async throws
    func removeTrack(_ item: TrackItem) async throws
    func removeTracks(trackerId: String, sourceKey: String) async throws
    func setChapterOffset(
        trackerId: String,
        sourceKey: String,
        mangaKey: String,
        chapterOffset: Int
    ) async throws

    func loadPageTrackingState() async -> PageTrackingState
    func savePageTrackingState(_ state: PageTrackingState) async
}

/// In-memory TrackStore for tests.
public actor InMemoryTrackStore: TrackStore {
    private var items: [TrackItem] = []
    private var pageState = PageTrackingState()

    public init() {}

    public func tracks(sourceKey: String, mangaKey: String) async -> [TrackItem] {
        items.filter { $0.sourceId == sourceKey && $0.mangaId == mangaKey }
    }

    public func tracks(trackerId: String) async -> [TrackItem] {
        items.filter { $0.trackerId == trackerId }
    }

    public func hasTrack(sourceKey: String, mangaKey: String) async -> Bool {
        items.contains { $0.sourceId == sourceKey && $0.mangaId == mangaKey }
    }

    public func saveTrack(_ item: TrackItem) async throws {
        if let idx = items.firstIndex(where: {
            $0.trackerId == item.trackerId && $0.sourceId == item.sourceId && $0.mangaId == item.mangaId
        }) {
            items[idx] = item
        } else {
            items.append(item)
        }
    }

    public func removeTrack(_ item: TrackItem) async throws {
        items.removeAll {
            $0.trackerId == item.trackerId && $0.sourceId == item.sourceId && $0.mangaId == item.mangaId
        }
    }

    public func removeTracks(trackerId: String, sourceKey: String) async throws {
        items.removeAll {
            $0.trackerId == trackerId && $0.sourceId == sourceKey
                || ($0.trackerId == trackerId && $0.id.hasPrefix("\(sourceKey)|"))
        }
    }

    public func setChapterOffset(
        trackerId: String,
        sourceKey: String,
        mangaKey: String,
        chapterOffset: Int
    ) async throws {
        if let idx = items.firstIndex(where: {
            $0.trackerId == trackerId && $0.sourceId == sourceKey && $0.mangaId == mangaKey
        }) {
            var item = items[idx]
            item = TrackItem(
                id: item.id,
                trackerId: item.trackerId,
                sourceId: item.sourceId,
                mangaId: item.mangaId,
                title: item.title,
                state: item.state,
                chapterOffset: chapterOffset
            )
            items[idx] = item
        }
    }

    public func loadPageTrackingState() async -> PageTrackingState { pageState }
    public func savePageTrackingState(_ state: PageTrackingState) async { pageState = state }
}
