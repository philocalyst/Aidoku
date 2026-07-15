//
//  MangaBakaTracker.swift
//  AidokuTracking
//

import Foundation

public final class MangaBakaTracker: OAuthTracker, @unchecked Sendable {
    public let id = "mangabaka"
    public let name = "MangaBaka"
    public let iconName: String? = "mangabaka"
    public let callbackHost = "mangabaka-auth"

    public let api: MangaBakaApi
    private let store: any KeyValueStore
    private let logger: any TrackingLogger
    private let dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS'Z'"

    public var oauthClient: OAuthClient { api.oauth }

    public init(
        network: any NetworkSession = URLSessionNetworkSession(),
        store: any KeyValueStore,
        reloginNotifier: any ReloginNotifier = NoOpReloginNotifier(),
        logger: any TrackingLogger = NoOpTrackingLogger()
    ) {
        self.store = store
        self.logger = logger
        self.api = MangaBakaApi(network: network, store: store, reloginNotifier: reloginNotifier)
    }

    public func accessToken() async -> String? {
        await store.string(forKey: "Tracker.\(id).token")
    }

    public func setAccessToken(_ token: String?) async {
        await store.setString(token, forKey: "Tracker.\(id).token")
    }

    public func getTrackerInfo() async throws -> TrackerInfo {
        .init(supportedStatuses: TrackStatus.defaultStatuses, scoreType: .hundredPoint)
    }

    public func register(trackId: String, highestChapterRead: Float?, earliestReadDate: Date?) async throws -> String? {
        guard let seriesId = Int(trackId) else { throw MangaBakaTrackerError.invalidId }
        let entry = try? await api.getLibraryEntry(seriesId: seriesId)
        if entry == nil {
            try await api.updateLibraryEntry(seriesId: seriesId, create: true, data: .init(
                state: highestChapterRead != nil ? .reading : .planToRead,
                progressChapter: highestChapterRead.flatMap { Int(floor($0)) },
                startDate: earliestReadDate?.dateString(format: dateFormat)
            ))
        }
        return nil
    }

    public func update(trackId: String, update: TrackUpdate) async throws {
        guard let seriesId = Int(trackId) else { throw MangaBakaTrackerError.invalidId }
        let data = MangaBakaLibraryEntry(
            id: nil,
            seriesId: nil,
            state: update.status.map(MangaBakaLibraryState.init),
            rating: update.score,
            progressChapter: update.lastReadChapter.map { Int(floor($0)) },
            progressVolume: update.lastReadVolume,
            startDate: update.startReadDate?.dateString(format: dateFormat),
            finishDate: update.finishReadDate?.dateString(format: dateFormat)
        )
        try await api.updateLibraryEntry(seriesId: seriesId, data: data)
    }

    public func getState(trackId: String) async throws -> TrackState {
        guard let seriesId = Int(trackId) else { throw MangaBakaTrackerError.invalidId }
        let series = try await api.getSeries(id: seriesId)
        let libraryEntry = try await api.getLibraryEntry(seriesId: seriesId)
        return TrackState(
            score: libraryEntry.rating,
            status: libraryEntry.state?.into(),
            lastReadChapter: libraryEntry.progressChapter.map(Float.init),
            lastReadVolume: libraryEntry.progressVolume,
            totalChapters: series.status == .releasing ? nil : series.totalChapters.flatMap(Int.init),
            totalVolumes: series.status == .releasing ? nil : series.finalVolume.flatMap(Int.init),
            startReadDate: libraryEntry.startDate?.date(format: dateFormat),
            finishReadDate: libraryEntry.finishDate?.date(format: dateFormat)
        )
    }

    public func getUrl(trackId: String) async -> URL? {
        URL(string: "https://mangabaka.org/\(trackId)")
    }

    public func search(for manga: TrackableManga, includeNsfw: Bool) async throws -> [TrackSearchItem] {
        try await search(title: manga.title, includeNsfw: includeNsfw)
    }

    public func search(title: String, includeNsfw: Bool) async throws -> [TrackSearchItem] {
        let results = try await api.search(query: title, nsfw: includeNsfw)
        let libraryEntries: [MangaBakaLibraryEntry]
        do {
            libraryEntries = try await api.getLibraryEntries(seriesIds: results.map(\.id))
        } catch {
            await logger.error("Failed to fetch library entries (\(id)): \(error)")
            libraryEntries = []
        }
        return results.map { series in
            TrackSearchItem(
                id: String(series.id),
                title: series.title,
                coverUrl: series.cover.raw.url,
                description: series.description,
                status: series.status.into(),
                type: series.type.into(),
                tracked: libraryEntries.contains(where: { $0.seriesId == series.id })
            )
        }
    }

    public func getAuthenticationUrl() async -> URL? {
        await api.oauth.getAuthenticationUrl(
            redirectUri: "aidoku://\(callbackHost)",
            extraQueryItems: ["scope": "library.read+library.write+profile+offline_access+openid"]
        )
    }

    public func handleAuthenticationCallback(url: URL) async {
        if let authCode = url.queryParameters?["code"] {
            guard let oauth = await api.oauth.getAccessToken(
                authCode: authCode,
                redirectUri: "aidoku://\(callbackHost)"
            ) else { return }
            await setAccessToken(oauth.accessToken)
            await store.setData(try? JSONEncoder().encode(oauth), forKey: "Tracker.\(id).oauth")
        }
    }
}

public enum MangaBakaTrackerError: Error, Sendable {
    case invalidId
}
