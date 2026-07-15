//
//  SuwayomiTracker.swift
//  AidokuTracking
//

import AidokuDomain
import Foundation

public final class SuwayomiTracker: EnhancedTracker, PageTracker, @unchecked Sendable {
    public static let sourceKeyPrefix = "suwayomi"

    public let id = "suwayomi"
    public let name = "Suwayomi"
    public let iconName: String? = "suwayomi"

    public var isLoggedIn: Bool {
        get async { true }
    }

    private let api: SuwayomiApi
    private let auth: any ServerAuthProvider
    private let trackStore: any TrackStore
    private let idSeparator: Character = "|"

    public init(
        network: any NetworkSession = URLSessionNetworkSession(),
        auth: any ServerAuthProvider,
        trackStore: any TrackStore
    ) {
        self.auth = auth
        self.trackStore = trackStore
        self.api = SuwayomiApi(network: network, auth: auth)
    }

    public func getTrackerInfo() async throws -> TrackerInfo {
        .init(supportedStatuses: [], scoreType: .tenPoint, scoreOptions: [])
    }

    public func register(trackId: String, highestChapterRead: Float?, earliestReadDate: Date?) async throws -> String? {
        guard let highestChapterRead else { return nil }
        let (sourceKey, seriesId) = try idParts(from: trackId)
        let state = try? await api.getState(sourceKey: sourceKey, seriesId: seriesId)
        let lastReadChapter = state?.lastReadChapter ?? 0
        if state?.lastReadChapter == nil || highestChapterRead > lastReadChapter {
            try await api.update(
                sourceKey: sourceKey,
                seriesId: seriesId,
                update: .init(lastReadChapter: highestChapterRead)
            )
        }
        return nil
    }

    public func update(trackId: String, update: TrackUpdate) async throws {
        let (sourceKey, seriesId) = try idParts(from: trackId)
        try await api.update(sourceKey: sourceKey, seriesId: seriesId, update: update)
    }

    public func getState(trackId: String) async throws -> TrackState {
        let (sourceKey, seriesId) = try idParts(from: trackId)
        let state = try await api.getState(sourceKey: sourceKey, seriesId: seriesId)
        guard let state else {
            throw SuwayomiTrackerError.getStateFailed
        }
        return state
    }

    public func search(for manga: TrackableManga, includeNsfw: Bool) async throws -> [TrackSearchItem] {
        let state = try await api.getState(sourceKey: manga.sourceKey, seriesId: manga.mangaKey)
        if state != nil {
            return [.init(id: "\(manga.sourceKey)\(idSeparator)\(manga.mangaKey)", tracked: true)]
        }
        return []
    }

    public func getUrl(trackId: String) async -> URL? { nil }

    public func canRegister(sourceKey: String, mangaKey: String) async -> Bool {
        guard sourceKey.hasPrefix(Self.sourceKeyPrefix) else { return false }
        let trackingDisabled = await auth.isTrackingDisabled(sourceKey: sourceKey)
        return !trackingDisabled
    }

    public func setProgress(trackId: String, chapter: ChapterDTO, progress: ChapterReadProgress) async throws {
        let (sourceKey, seriesId) = try idParts(from: trackId)
        guard let seriesIdInt = Int(seriesId), let chapterId = Int(chapter.id.chapterKey) else {
            throw SuwayomiTrackerError.invalidId
        }
        try await api.updateReadProgress(
            sourceKey: sourceKey,
            seriesId: seriesIdInt,
            chapterId: chapterId,
            progress: progress
        )
    }

    public func getProgress(trackId: String, chapters: [ChapterDTO]) async throws -> [String: ChapterReadProgress] {
        let (sourceKey, seriesId) = try idParts(from: trackId)
        return try await api.getSeriesReadProgress(sourceKey: sourceKey, seriesId: seriesId)
    }

    public func logout() async throws {}

    public func removeTrackItems(sourceKey: String) async throws {
        try await trackStore.removeTracks(trackerId: id, sourceKey: sourceKey)
    }

    private func idParts(from id: String) throws -> (sourceKey: String, seriesId: String) {
        let split = id.split(separator: idSeparator, maxSplits: 2).map(String.init)
        guard split.count == 2 else { throw SuwayomiTrackerError.invalidId }
        return (sourceKey: split[0], seriesId: split[1])
    }
}

public enum SuwayomiTrackerError: Error, Sendable {
    case invalidId
    case getStateFailed
}
