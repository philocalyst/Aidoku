//
//  BangumiTracker.swift
//  AidokuTracking
//

import AidokuDomain
import Foundation

public final class BangumiTracker: OAuthTracker, @unchecked Sendable {
    public let id = "bangumi"
    public let name = "Bangumi"
    public let iconName: String? = "bangumi"
    public let callbackHost = "bangumi-auth"

    public let api: BangumiApi
    private let store: any KeyValueStore

    public var oauthClient: OAuthClient { api.oauth }

    public init(
        network: any NetworkSession = URLSessionNetworkSession(),
        store: any KeyValueStore,
        reloginNotifier: any ReloginNotifier = NoOpReloginNotifier()
    ) {
        self.store = store
        self.api = BangumiApi(network: network, store: store, reloginNotifier: reloginNotifier)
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
        guard let subjectId = Int(trackId) else { throw BangumiTrackerError.invalidId }
        let state = await api.getSubjectState(id: subjectId)
        if state?.collect == nil {
            await api.update(subject: subjectId, update: TrackUpdate(
                status: earliestReadDate != nil ? .reading : .planning,
                lastReadChapter: highestChapterRead,
                startReadDate: earliestReadDate
            ))
        }
        return nil
    }

    public func update(trackId: String, update: TrackUpdate) async throws {
        guard let subjectId = Int(trackId) else { throw BangumiTrackerError.invalidId }
        let success = await api.update(subject: subjectId, update: update)
        if !success { throw BangumiTrackerError.updateFailed }
    }

    public func getState(trackId: String) async throws -> TrackState {
        guard let subjectId = Int(trackId) else { throw BangumiTrackerError.invalidId }
        guard await isLoggedIn else { throw BangumiTrackerError.notLoggedIn }
        guard let result = await api.getSubjectState(id: subjectId) else {
            throw BangumiTrackerError.getStateFailed
        }
        let subject = await api.getSubject(id: subjectId)
        return TrackState(
            score: result.rate,
            status: status(from: result.collect),
            lastReadChapter: Float(result.ep_status ?? 0),
            lastReadVolume: result.vol_status,
            totalChapters: subject?.eps ?? subject?.total_episodes,
            totalVolumes: subject?.volumes
        )
    }

    public func getUrl(trackId: String) async -> URL? {
        URL(string: "https://bgm.tv/subject/\(trackId)")
    }

    public func search(for manga: TrackableManga, includeNsfw: Bool) async throws -> [TrackSearchItem] {
        try await search(title: manga.title, includeNsfw: includeNsfw)
    }

    public func search(title: String, includeNsfw: Bool) async throws -> [TrackSearchItem] {
        if
            let url = URL(string: title),
            url.host == "bgm.tv" || url.host == "bangumi.tv",
            case let pathComponents = url.pathComponents,
            pathComponents.count >= 3,
            pathComponents[1] == "subject",
            let subjectId = Int(pathComponents[2])
        {
            guard let subject = await api.getSubject(id: subjectId) else { return [] }
            return [TrackSearchItem(
                id: String(subject.id),
                title: displayTitle(for: subject),
                coverUrl: coverUrl(for: subject),
                description: subject.summary,
                status: publishingStatus(for: subject),
                type: subjectType(for: subject),
                tracked: false
            )]
        }
        guard let subjects = await api.search(query: title, nsfw: includeNsfw) else { return [] }
        return subjects.map {
            TrackSearchItem(
                id: String($0.id),
                title: displayTitle(for: $0),
                coverUrl: coverUrl(for: $0),
                description: $0.summary,
                status: publishingStatus(for: $0),
                type: subjectType(for: $0),
                tracked: false
            )
        }
    }

    public func getAuthenticationUrl() async -> URL? {
        await api.oauth.getAuthenticationUrl(responseType: "code", redirectUri: "aidoku://bangumi-auth")
    }

    public func handleAuthenticationCallback(url: URL) async {
        guard let code = url.queryParameters?["code"] else { return }
        if let oauth = await api.getAccessToken(authCode: code) {
            await setAccessToken(oauth.accessToken)
            await store.setData(try? JSONEncoder().encode(oauth), forKey: "Tracker.\(id).oauth")
        }
    }

    private func displayTitle(for subject: BangumiSubject) -> String {
        if let nameCn = subject.name_cn, !nameCn.isEmpty { return nameCn }
        if let name = subject.name, !name.isEmpty { return name }
        return "Unknown Title"
    }

    private func coverUrl(for subject: BangumiSubject) -> String? {
        [
            subject.images?.large,
            subject.images?.common,
            subject.images?.medium,
            subject.images?.small,
            subject.images?.grid
        ].compactMap { $0 }.first { !$0.isEmpty }
    }

    private func status(from statusString: String?) -> TrackStatus {
        switch statusString {
        case "wish": return .planning
        case "collect": return .completed
        case "do": return .reading
        case "on_hold": return .paused
        case "dropped": return .dropped
        case nil: return .none
        default: return .planning
        }
    }

    private func publishingStatus(for subject: BangumiSubject) -> PublishingStatus {
        if (subject.volumes ?? 0) > 0 || (subject.eps ?? 0) > 0 || (subject.total_episodes ?? 0) > 0 {
            return .completed
        }
        return .ongoing
    }

    private func subjectType(for subject: BangumiSubject) -> MediaType {
        if let series = subject.series {
            if !series { return .oneShot }
            if let platform = subject.platform, platform == "漫画" { return .manga }
            return .novel
        }
        switch subject.type {
        case 1: return .manga
        default: return .novel
        }
    }
}

public enum BangumiTrackerError: Error, Sendable {
    case invalidId
    case getStateFailed
    case notLoggedIn
    case updateFailed
}
