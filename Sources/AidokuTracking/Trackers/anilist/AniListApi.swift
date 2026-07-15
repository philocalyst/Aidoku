//
//  AniListApi.swift
//  AidokuTracking
//

import Foundation

public actor AniListApi {
    private let encoder = JSONEncoder()
    private let network: any NetworkSession
    private let store: any KeyValueStore

    public nonisolated let oauth: OAuthClient

    private var scoreType: String?

    public init(
        network: any NetworkSession = URLSessionNetworkSession(),
        store: any KeyValueStore,
        reloginNotifier: any ReloginNotifier = NoOpReloginNotifier()
    ) {
        self.network = network
        self.store = store
        self.oauth = OAuthClient(
            id: "anilist",
            clientId: "8912",
            baseUrl: "https://anilist.co/api/v2/oauth",
            network: network,
            store: store,
            reloginNotifier: reloginNotifier
        )
    }

    public func search(query: String, nsfw: Bool = true) async -> ALPage? {
        let response: GraphQLResponse<AniListSearchResponse>? = await request(
            GraphQLVariableQuery(
                query: nsfw ? AniListQueries.searchQueryNsfw : AniListQueries.searchQuery,
                variables: AniListSearchVars(search: query)
            )
        )
        return response?.data?.Page
    }

    public func getMedia(id: Int) async -> Media? {
        let response: GraphQLResponse<AniListMediaStatusResponse>? = await request(
            GraphQLVariableQuery(query: AniListQueries.mediaQuery, variables: AniListMediaStatusVars(id: id))
        )
        return response?.data?.Media
    }

    public func getMediaState(id: Int) async -> Media? {
        let response: GraphQLResponse<AniListMediaStatusResponse>? = await request(
            GraphQLVariableQuery(query: AniListQueries.mediaStatusQuery, variables: AniListMediaStatusVars(id: id))
        )
        return response?.data?.Media
    }

    @discardableResult
    public func update(media: Int, update: TrackUpdate) async -> GraphQLResponse<AniListUpdateResponse>? {
        await request(
            GraphQLVariableQuery(
                query: AniListQueries.updateMediaQuery,
                variables: AniListUpdateMediaVars(
                    id: media,
                    status: update.status.flatMap(statusString(for:)),
                    progress: update.lastReadChapter.map { Int($0) },
                    volumes: update.lastReadVolume,
                    score: update.score,
                    startedAt: encodeDate(update.startReadDate),
                    completedAt: encodeDate(update.finishReadDate)
                )
            )
        )
    }

    public func getUser() async -> User? {
        let response: GraphQLResponse<AniListViewerResponse>? = await request(
            GraphQLQuery(query: AniListQueries.viewerQuery)
        )
        return response?.data?.Viewer
    }

    public func getScoreType() async -> String {
        if let scoreType { return scoreType }
        let user = await getUser()
        scoreType = user?.mediaListOptions?.scoreFormat
        return scoreType ?? "POINT_10"
    }

    private func request<T: Codable & Sendable, D: Encodable>(_ data: D) async -> GraphQLResponse<T>? {
        let url = URL(string: "https://graphql.anilist.co")!
        var request = await oauth.authorizedRequest(for: url)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpMethod = "POST"
        request.httpBody = try? encoder.encode(data)

        let response: GraphQLResponse<T>? = try? await network.object(from: request)
        if response.map({ $0.errors?.contains(where: { $0.status == 400 }) ?? false }) ?? true {
            let isLoggedIn = await store.string(forKey: "Tracker.anilist.token") != nil
            if isLoggedIn {
                await oauth.showReloginAlert(trackerName: "AniList")
            }
        }
        return response
    }

    private func encodeDate(_ value: Date?) -> AniListDate? {
        guard let date = value else { return nil }
        if date == Date(timeIntervalSince1970: 0) {
            return AniListDate(year: 0, month: 0, day: 0)
        }
        let components = Calendar.current.dateComponents([.day, .month, .year], from: date)
        return AniListDate(year: components.year, month: components.month, day: components.day)
    }

    private func statusString(for status: TrackStatus) -> String? {
        if status == .reading { return "CURRENT" }
        if status == .planning { return "PLANNING" }
        if status == .completed { return "COMPLETED" }
        if status == .dropped { return "DROPPED" }
        if status == .paused { return "PAUSED" }
        if status == .rereading { return "REPEATING" }
        return nil
    }
}
