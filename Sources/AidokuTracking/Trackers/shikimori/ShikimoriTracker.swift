//
//  ShikimoriTracker.swift
//  AidokuTracking
//

import Foundation

public final class ShikimoriTracker: OAuthTracker, @unchecked Sendable {
    public let id = "shikimori"
    public let name = "Shikimori"
    public let iconName: String? = "shikimori"
    public let callbackHost = "shikimori-auth"

    public let api: ShikimoriApi
    private let store: any KeyValueStore

    public var oauthClient: OAuthClient { api.oauth }

    public init(
        network: any NetworkSession = URLSessionNetworkSession(),
        store: any KeyValueStore,
        reloginNotifier: any ReloginNotifier = NoOpReloginNotifier(),
        logger: any TrackingLogger = NoOpTrackingLogger()
    ) {
        self.store = store
        self.api = ShikimoriApi(network: network, store: store, reloginNotifier: reloginNotifier, logger: logger)
    }

    public func accessToken() async -> String? {
        await store.string(forKey: "Tracker.\(id).token")
    }

    public func setAccessToken(_ token: String?) async {
        await store.setString(token, forKey: "Tracker.\(id).token")
    }

    public func getTrackerInfo() async throws -> TrackerInfo {
        .init(supportedStatuses: TrackStatus.defaultStatuses, scoreType: .tenPoint)
    }

    public func register(trackId: String, highestChapterRead: Float?, earliestReadDate: Date?) async throws -> String? {
        await api.register(trackId: trackId, highestChapterRead: highestChapterRead, earliestReadDate: earliestReadDate)
    }

    public func update(trackId: String, update: TrackUpdate) async throws {
        await api.update(trackId: trackId, update: update)
    }

    public func getState(trackId: String) async throws -> TrackState {
        await api.getState(trackId)
    }

    public func getUrl(trackId: String) async -> URL? {
        guard let mangaId = await api.getMangaIdByRate(trackId: trackId) else { return nil }
        return URL(string: oauthClient.baseUrl + "/mangas/\(mangaId)")
    }

    public func search(for manga: TrackableManga, includeNsfw: Bool) async throws -> [TrackSearchItem] {
        try await search(title: manga.title, includeNsfw: includeNsfw)
    }

    public func search(title: String, includeNsfw: Bool) async throws -> [TrackSearchItem] {
        guard let result = await api.search(query: title, censored: !includeNsfw) else { return [] }
        return result.data?.mangas.map {
            TrackSearchItem(
                id: $0.id,
                title: $0.russian ?? $0.name,
                coverUrl: $0.poster.mini2xUrl,
                type: mediaType(from: $0.kind),
                tracked: false
            )
        } ?? []
    }

    public func getAuthenticationUrl() async -> URL? {
        await api.oauth.getAuthenticationUrl(
            responseType: "code",
            path: "/oauth/authorize",
            redirectUri: "aidoku://shikimori-auth",
            extraQueryItems: ["scope": "user_rates"]
        )
    }

    public func handleAuthenticationCallback(url: URL) async {
        if let authCode = url.queryParameters?["code"] {
            let oauth = await api.getAccessToken(authCode: authCode)
            await setAccessToken(oauth?.accessToken)
            await store.setData(try? JSONEncoder().encode(oauth), forKey: "Tracker.\(id).oauth")
        }
    }

    private func mediaType(from typeString: String) -> MediaType {
        switch typeString {
        case "manga": return .manga
        case "novel", "light_novel": return .novel
        case "one_shot": return .oneShot
        case "manhwa": return .manhwa
        case "manhua": return .manhua
        default: return .unknown
        }
    }
}
