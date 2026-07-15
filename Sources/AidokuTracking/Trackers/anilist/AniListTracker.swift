//
//  AniListTracker.swift
//  AidokuTracking
//

import AidokuDomain
import Foundation

public final class AniListTracker: OAuthTracker, @unchecked Sendable {
    public let id = "anilist"
    public let name = "AniList"
    public let iconName: String? = "anilist"
    public let callbackHost = "anilist-auth"

    public let api: AniListApi
    private let store: any KeyValueStore

    public var oauthClient: OAuthClient { api.oauth }

    public init(
        network: any NetworkSession = URLSessionNetworkSession(),
        store: any KeyValueStore,
        reloginNotifier: any ReloginNotifier = NoOpReloginNotifier()
    ) {
        self.store = store
        self.api = AniListApi(network: network, store: store, reloginNotifier: reloginNotifier)
    }

    public func accessToken() async -> String? {
        await store.string(forKey: "Tracker.\(id).token")
    }

    public func setAccessToken(_ token: String?) async {
        await store.setString(token, forKey: "Tracker.\(id).token")
    }

    public func getTrackerInfo() async throws -> TrackerInfo {
        let scoreType: TrackScoreType
        let scoreOptions: [(String, Int)]
        if await isLoggedIn {
            let scoreFormat = await api.getScoreType()
            switch scoreFormat {
            case "POINT_100":
                scoreType = .hundredPoint
                scoreOptions = []
            case "POINT_10_DECIMAL":
                scoreType = .tenPointDecimal
                scoreOptions = []
            case "POINT_10":
                scoreType = .tenPoint
                scoreOptions = []
            case "POINT_5":
                scoreType = .optionList
                scoreOptions = Array(0...5).map { ("\($0) ★", $0 == 0 ? 0 : $0 * 20 - 10) }
            case "POINT_3":
                scoreType = .optionList
                scoreOptions = [
                    ("-", 0),
                    ("😦", 35),
                    ("😐", 60),
                    ("😊", 85)
                ]
            default:
                scoreType = .tenPoint
                scoreOptions = []
            }
        } else {
            scoreType = .tenPoint
            scoreOptions = []
        }
        return .init(
            supportedStatuses: TrackStatus.defaultStatuses,
            scoreType: scoreType,
            scoreOptions: scoreOptions
        )
    }

    public func option(for score: Int, options: [(String, Int)]) async -> String? {
        let isSmilies = options.count == 4
        let isStars = options.count == 6
        if isSmilies {
            if score == 0 { return options[0].0 }
            else if score <= 35 { return options[1].0 }
            else if score <= 60 { return options[2].0 }
            else { return options[3].0 }
        } else if isStars {
            if score == 0 { return options[0].0 }
            let index = Int(max(1, min((Float(score) + 10) / 20, 5)).rounded())
            return options[index].0
        }
        return nil
    }

    public func register(trackId: String, highestChapterRead: Float?, earliestReadDate: Date?) async throws -> String? {
        guard let mediaId = Int(trackId) else { throw AniListTrackerError.invalidId }
        let state = await api.getMediaState(id: mediaId)
        if state?.mediaListEntry?.status == nil {
            await api.update(media: mediaId, update: TrackUpdate(
                status: earliestReadDate != nil ? .reading : .planning,
                lastReadChapter: highestChapterRead,
                startReadDate: earliestReadDate
            ))
        }
        return nil
    }

    public func update(trackId: String, update: TrackUpdate) async throws {
        guard let mediaId = Int(trackId) else { throw AniListTrackerError.invalidId }
        var update = update
        let scoreType = await api.getScoreType()
        if scoreType == "POINT_10", let score = update.score {
            update.score = score * 10
        }
        await api.update(media: mediaId, update: update)
    }

    public func getState(trackId: String) async throws -> TrackState {
        guard let mediaId = Int(trackId) else { throw AniListTrackerError.invalidId }
        guard let result = await api.getMediaState(id: mediaId) else {
            throw AniListTrackerError.getStateFailed
        }
        let scoreType = await api.getScoreType()
        let score: Int?
        if let scoreRaw = result.mediaListEntry?.score {
            score = scoreType == "POINT_10" ? Int(scoreRaw / 10) : Int(scoreRaw)
        } else {
            score = nil
        }
        return TrackState(
            score: score,
            status: status(from: result.mediaListEntry?.status),
            lastReadChapter: Float(result.mediaListEntry?.progress ?? 0),
            lastReadVolume: result.mediaListEntry?.progressVolumes,
            totalChapters: result.chapters,
            totalVolumes: result.volumes,
            startReadDate: decodeDate(result.mediaListEntry?.startedAt),
            finishReadDate: decodeDate(result.mediaListEntry?.completedAt)
        )
    }

    public func getUrl(trackId: String) async -> URL? {
        URL(string: "https://anilist.co/manga/\(trackId)")
    }

    public func search(for manga: TrackableManga, includeNsfw: Bool) async throws -> [TrackSearchItem] {
        try await search(title: manga.title, includeNsfw: includeNsfw)
    }

    public func search(title: String, includeNsfw: Bool) async throws -> [TrackSearchItem] {
        if
            let url = URL(string: title),
            url.host == "anilist.co",
            case let pathComponents = url.pathComponents,
            pathComponents.count >= 3,
            let mediaId = Int(pathComponents[2])
        {
            guard let media = await api.getMedia(id: mediaId) else { return [] }
            return [TrackSearchItem(
                id: String(media.id ?? 0),
                title: media.title?.userPreferred,
                coverUrl: media.coverImage?.medium,
                description: media.description,
                status: publishingStatus(from: media.status ?? ""),
                type: mediaType(from: media.format ?? ""),
                tracked: media.mediaListEntry != nil
            )]
        }
        guard let page = await api.search(query: title, nsfw: includeNsfw) else { return [] }
        return page.media.map {
            TrackSearchItem(
                id: String($0.id ?? 0),
                title: $0.title?.userPreferred,
                coverUrl: $0.coverImage?.medium,
                description: $0.description,
                status: publishingStatus(from: $0.status ?? ""),
                type: mediaType(from: $0.format ?? ""),
                tracked: $0.mediaListEntry != nil
            )
        }
    }

    public func getAuthenticationUrl() async -> URL? {
        await api.oauth.getAuthenticationUrl(responseType: "token")
    }

    public func handleAuthenticationCallback(url: URL) async {
        var components = URLComponents()
        components.query = url.fragment
        guard let queryItems = components.queryItems else { return }
        let params = queryItems.reduce(into: [String: String]()) { result, item in
            result[item.name] = item.value
        }
        guard let accessToken = params["access_token"] else { return }
        let oauth = OAuthResponse(
            tokenType: params["token_type"],
            refreshToken: nil,
            accessToken: accessToken,
            expiresIn: Int(params["expires_in"] ?? "0")
        )
        await setAccessToken(oauth.accessToken)
        await store.setData(try? JSONEncoder().encode(oauth), forKey: "Tracker.\(id).oauth")
        await api.oauth.setTokens(oauth)
    }

    private func status(from statusString: String?) -> TrackStatus {
        switch statusString {
        case "CURRENT": return .reading
        case "PLANNING": return .planning
        case "COMPLETED": return .completed
        case "DROPPED": return .dropped
        case "PAUSED": return .paused
        case "REPEATING": return .rereading
        case nil: return .none
        default: return .planning
        }
    }

    private func publishingStatus(from statusString: String) -> PublishingStatus {
        switch statusString {
        case "FINISHED": return .completed
        case "RELEASING": return .ongoing
        case "NOT_YET_RELEASED": return .notPublished
        case "CANCELLED": return .cancelled
        case "HIATUS": return .hiatus
        default: return .unknown
        }
    }

    private func mediaType(from typeString: String) -> MediaType {
        switch typeString {
        case "MANGA": return .manga
        case "NOVEL": return .novel
        case "ONE_SHOT": return .oneShot
        default: return .unknown
        }
    }

    private func decodeDate(_ value: AniListDate?) -> Date? {
        if let day = value?.day, let month = value?.month, let year = value?.year {
            return Calendar.current.date(from: DateComponents(year: year, month: month, day: day))
        }
        return nil
    }
}

public enum AniListTrackerError: Error, Sendable {
    case invalidId
    case getStateFailed
}
