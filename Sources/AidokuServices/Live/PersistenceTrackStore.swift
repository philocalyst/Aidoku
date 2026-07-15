//
//  PersistenceTrackStore.swift
//  AidokuServices
//
//  GRDB-backed TrackStore for AidokuTracking.
//

import AidokuDomain
import AidokuPersistence
import AidokuTracking
import Foundation

/// `TrackStore` implementation over `AppDatabase.track`.
public actor PersistenceTrackStore: TrackStore {
    private let database: AppDatabase
    private var pageState = PageTrackingState()
    private let pageStateURL: URL?

    public init(database: AppDatabase, pageStateURL: URL? = nil) {
        self.database = database
        self.pageStateURL = pageStateURL
        if let pageStateURL,
           let data = try? Data(contentsOf: pageStateURL),
           let decoded = try? JSONDecoder().decode(PageTrackingState.self, from: data) {
            self.pageState = decoded
        }
    }

    public func tracks(sourceKey: String, mangaKey: String) async -> [TrackItem] {
        (try? database.track.get(sourceId: sourceKey, mangaId: mangaKey))?.map(Self.map) ?? []
    }

    public func tracks(trackerId: String) async -> [TrackItem] {
        (try? database.track.get(trackerId: trackerId))?.map(Self.map) ?? []
    }

    public func hasTrack(sourceKey: String, mangaKey: String) async -> Bool {
        (try? database.track.has(sourceId: sourceKey, mangaId: mangaKey)) ?? false
    }

    public func saveTrack(_ item: TrackItem) async throws {
        // Upsert: remove existing then create.
        try? database.track.remove(
            trackerId: item.trackerId,
            sourceId: item.sourceId,
            mangaId: item.mangaId
        )
        _ = try database.track.create(
            id: item.id,
            trackerId: item.trackerId,
            sourceId: item.sourceId,
            mangaId: item.mangaId,
            title: item.title,
            chapterOffset: item.chapterOffset
        )
    }

    public func removeTrack(_ item: TrackItem) async throws {
        try database.track.remove(
            trackerId: item.trackerId,
            sourceId: item.sourceId,
            mangaId: item.mangaId
        )
    }

    public func removeTracks(trackerId: String, sourceKey: String) async throws {
        let items = try database.track.get(trackerId: trackerId)
        for item in items where item.mangaId.sourceKey == sourceKey {
            try database.track.remove(
                trackerId: trackerId,
                sourceId: item.mangaId.sourceKey,
                mangaId: item.mangaId.mangaKey
            )
        }
    }

    public func setChapterOffset(
        trackerId: String,
        sourceKey: String,
        mangaKey: String,
        chapterOffset: Int
    ) async throws {
        try database.track.setChapterOffset(
            trackerId: trackerId,
            sourceId: sourceKey,
            mangaId: mangaKey,
            chapterOffset: chapterOffset
        )
    }

    public func loadPageTrackingState() async -> PageTrackingState {
        pageState
    }

    public func savePageTrackingState(_ state: PageTrackingState) async {
        pageState = state
        guard let pageStateURL else { return }
        if let data = try? JSONEncoder().encode(state) {
            try? data.write(to: pageStateURL, options: .atomic)
        }
    }

    private static func map(_ dto: TrackDTO) -> TrackItem {
        TrackItem(
            id: dto.remoteId,
            trackerId: dto.trackerId,
            sourceId: dto.mangaId.sourceKey,
            mangaId: dto.mangaId.mangaKey,
            title: dto.title,
            chapterOffset: dto.chapterOffset
        )
    }
}
