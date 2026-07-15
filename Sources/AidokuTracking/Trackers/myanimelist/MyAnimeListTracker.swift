//
//  MyAnimeListTracker.swift
//  AidokuTracking
//

import AidokuDomain
import Foundation

public final class MyAnimeListTracker: OAuthTracker, @unchecked Sendable {
    public let id = "myanimelist"
    public let name = "MyAnimeList"
    public let iconName: String? = "mal"
    public let callbackHost = "myanimelist-auth"

    public let api: MyAnimeListApi
    private let store: any KeyValueStore

    public var oauthClient: OAuthClient { api.oauth }

    public init(
        network: any NetworkSession = URLSessionNetworkSession(),
        store: any KeyValueStore,
        reloginNotifier: any ReloginNotifier = NoOpReloginNotifier()
    ) {
        self.store = store
        self.api = MyAnimeListApi(network: network, store: store, reloginNotifier: reloginNotifier)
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
        guard let mangaId = Int(trackId) else { throw MyAnimeListTrackerError.invalidId }
        let status = await api.getMangaStatus(id: mangaId)
        if status == nil {
            await api.updateMangaStatus(
                id: mangaId,
                status: MyAnimeListMangaStatus(
                    numChaptersRead: highestChapterRead.flatMap { Int(floor($0)) },
                    startDate: earliestReadDate?.dateString(format: "yyyy-MM-dd"),
                    status: highestChapterRead != nil ? "reading" : "plan_to_read"
                )
            )
        }
        return nil
    }

    public func update(trackId: String, update: TrackUpdate) async throws {
        guard let mangaId = Int(trackId) else { throw MyAnimeListTrackerError.invalidId }
        let status = MyAnimeListMangaStatus(
            isRereading: update.status != nil ? update.status?.rawValue == TrackStatus.rereading.rawValue : nil,
            numVolumesRead: update.lastReadVolume,
            numChaptersRead: update.lastReadChapter.map { Int(floor($0)) },
            startDate: update.startReadDate?.dateString(format: "yyyy-MM-dd"),
            finishDate: update.finishReadDate?.dateString(format: "yyyy-MM-dd"),
            status: update.status.flatMap { statusString(for: $0) },
            score: update.score
        )
        await api.updateMangaStatus(id: mangaId, status: status)
    }

    public func getState(trackId: String) async throws -> TrackState {
        guard let mangaId = Int(trackId) else { throw MyAnimeListTrackerError.invalidId }
        guard let manga = await api.getMangaWithStatus(id: mangaId) else {
            throw MyAnimeListTrackerError.getStateFailed
        }
        guard let status = manga.myListStatus else { return TrackState() }
        return TrackState(
            score: status.score,
            status: trackStatus(from: status.status ?? ""),
            lastReadChapter: status.numChaptersRead.map { Float($0) },
            lastReadVolume: status.numVolumesRead,
            totalChapters: manga.numChapters == 0 ? nil : manga.numChapters,
            totalVolumes: manga.numVolumes == 0 ? nil : manga.numVolumes,
            startReadDate: status.startDate?.date(format: "yyyy-MM-dd"),
            finishReadDate: status.finishDate?.date(format: "yyyy-MM-dd")
        )
    }

    public func getUrl(trackId: String) async -> URL? {
        URL(string: "https://myanimelist.net/manga/\(trackId)")
    }

    public func search(for manga: TrackableManga, includeNsfw: Bool) async throws -> [TrackSearchItem] {
        try await search(title: manga.title, includeNsfw: includeNsfw)
    }

    public func search(title: String, includeNsfw: Bool) async throws -> [TrackSearchItem] {
        (await api.search(query: title)?.data.concurrentMap { node -> TrackSearchItem in
            let details = await self.api.getMangaDetails(id: node.node.id)
            return TrackSearchItem(
                id: String(node.node.id),
                title: details?.title,
                coverUrl: details?.mainPicture?.large,
                description: details?.synopsis,
                status: self.publishingStatus(from: details?.status ?? ""),
                type: self.mediaType(from: details?.mediaType ?? ""),
                tracked: details?.myListStatus != nil
            )
        }) ?? []
    }

    public func handleAuthenticationCallback(url: URL) async {
        if let authCode = url.queryParameters?["code"] {
            guard let oauth = await api.oauth.getAccessToken(authCode: authCode) else { return }
            await setAccessToken(oauth.accessToken)
            await store.setData(try? JSONEncoder().encode(oauth), forKey: "Tracker.\(id).oauth")
        }
    }

    private func trackStatus(from statusString: String) -> TrackStatus? {
        switch statusString {
        case "reading": return .reading
        case "plan_to_read": return .planning
        case "completed": return .completed
        case "on_hold": return .paused
        case "dropped": return .dropped
        default: return nil
        }
    }

    private func statusString(for status: TrackStatus) -> String? {
        switch status.rawValue {
        case 1: return "reading"
        case 2: return "plan_to_read"
        case 3: return "completed"
        case 4: return "on_hold"
        case 5: return "dropped"
        default: return nil
        }
    }

    private func publishingStatus(from statusString: String) -> PublishingStatus {
        switch statusString {
        case "currently_publishing": return .ongoing
        case "finished": return .completed
        case "not_yet_published": return .notPublished
        default: return .ongoing
        }
    }

    private func mediaType(from typeString: String) -> MediaType {
        switch typeString {
        case "unknown": return .unknown
        case "manga": return .manga
        case "novel", "light_novel": return .novel
        case "manhwa": return .manhwa
        case "manhua": return .manhua
        case "oel": return .oel
        case "one_shot": return .oneShot
        case "doujinshi": return .manga
        default: return .manga
        }
    }
}

public enum MyAnimeListTrackerError: Error, Sendable {
    case invalidId
    case getStateFailed
}
