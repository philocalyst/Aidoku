//
//  ShikimoriApi.swift
//  AidokuTracking
//

import Foundation

public actor ShikimoriApi {
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()
    private let userAgent = "Aidoku"
    private let dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSxxx"
    private let network: any NetworkSession
    private let store: any KeyValueStore
    private let logger: any TrackingLogger

    public nonisolated let oauth: OAuthClient

    public init(
        network: any NetworkSession = URLSessionNetworkSession(),
        store: any KeyValueStore,
        reloginNotifier: any ReloginNotifier = NoOpReloginNotifier(),
        logger: any TrackingLogger = NoOpTrackingLogger()
    ) {
        self.network = network
        self.store = store
        self.logger = logger
        self.oauth = OAuthClient(
            id: "shikimori",
            clientId: "0pRPZsB87w9mp0gQe1HZbSiGt7FfVzJohPGhJKjayW4",
            clientSecret: "42vg9aoyPBnrvFoH1ey2GxbO24eVufOe8D0B6P756e8",
            baseUrl: "https://shikimori.io",
            network: network,
            store: store,
            reloginNotifier: reloginNotifier
        )
    }

    public func getAccessToken(authCode: String) async -> OAuthResponse? {
        guard let url = URL(string: oauth.baseUrl + "/oauth/token") else { return nil }
        let boundary = "--" + String(UUID().hashValue)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.httpBody = multipart(params: [
            "grant_type": "authorization_code",
            "client_id": oauth.clientId,
            "client_secret": oauth.clientSecret!,
            "redirect_uri": "aidoku://shikimori-auth",
            "scope": "users_rate",
            "code": authCode
        ], boundary: boundary)
        let response: OAuthResponse? = try? await network.object(from: request)
        await oauth.setTokens(response)
        return response
    }

    public func refreshAccessToken() async -> OAuthResponse? {
        guard let refreshToken = await oauth.tokens?.refreshToken else { return nil }
        guard let url = URL(string: oauth.baseUrl + "/oauth/token") else { return nil }
        var request = URLRequest(url: url)
        let boundary = "--" + String(UUID().hashValue)
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.httpMethod = "POST"
        request.httpBody = multipart(params: [
            "client_id": oauth.clientId,
            "client_secret": oauth.clientSecret!,
            "refresh_token": refreshToken,
            "grant_type": "refresh_token"
        ], boundary: boundary)
        let response: OAuthResponse? = try? await network.object(from: request)
        await oauth.setTokens(response)
        return response
    }

    public func search(query: String, censored: Bool = false) async -> GraphQLResponse<ShikimoriMangas>? {
        await requestGraphQL(
            GraphQLVariableQuery(
                query: ShikimoriQueries.searchQuery,
                variables: ShikimoriSearchVars(search: query, censored: censored)
            )
        )
    }

    public func register(trackId: String, highestChapterRead: Float?, earliestReadDate: Date?) async -> String? {
        var query: [String: String] = [:]
        query["user_rate[user_id]"] = await getUser()
        query["user_rate[target_id]"] = trackId
        query["user_rate[target_type]"] = "Manga"
        query["user_rate[status]"] = highestChapterRead != nil ? "watching" : "planned"
        if let highestChapterRead {
            query["user_rate[chapters]"] = String(highestChapterRead)
        }
        guard var url = URL(string: oauth.baseUrl + "/api/v2/user_rates") else { return nil }
        url.queryParameters = query
        var request = await authorizedRequest(for: url)
        request.httpMethod = "POST"
        guard
            let data = try? await requestData(urlRequest: request),
            let rate = try? decoder.decode(ShikimoriUserRate.self, from: data)
        else { return nil }
        return String(rate.id)
    }

    public func update(trackId: String, update: TrackUpdate) async {
        var query: [String: String] = [:]
        if let status = update.status {
            query["user_rate[status]"] = statusFromTrack(status)
        }
        if let score = update.score {
            query["user_rate[score]"] = String(score)
        }
        if let lastReadChapter = update.lastReadChapter {
            query["user_rate[chapters]"] = String(lastReadChapter)
        }
        if let lastReadVolume = update.lastReadVolume {
            query["user_rate[volumes]"] = String(lastReadVolume)
        }
        guard var url = URL(string: oauth.baseUrl + "/api/v2/user_rates/\(trackId)") else { return }
        url.queryParameters = query
        var request = await authorizedRequest(for: url)
        request.httpMethod = "PATCH"
        do {
            try await requestData(urlRequest: request)
        } catch {
            await logger.error("Shikimori Tracker: error updating tracker for \(trackId)")
        }
    }

    public func getState(_ trackId: String) async -> TrackState {
        guard
            let url = URL(string: oauth.baseUrl + "/api/v2/user_rates/\(trackId)"),
            let data = try? await requestData(urlRequest: await authorizedRequest(for: url)),
            let rate = try? decoder.decode(ShikimoriUserRate.self, from: data)
        else {
            return TrackState()
        }
        return TrackState(
            score: rate.score,
            status: statusFromString(rate.status),
            lastReadChapter: Float(rate.chapters),
            lastReadVolume: rate.volumes,
            startReadDate: rate.createdAt.date(format: dateFormat),
            finishReadDate: statusFromString(rate.status) == .completed
                ? rate.updatedAt.date(format: dateFormat)
                : nil
        )
    }

    public func getMangaIdByRate(trackId: String) async -> String? {
        guard
            let url = URL(string: oauth.baseUrl + "/api/v2/user_rates/\(trackId)"),
            let data = try? await requestData(urlRequest: await authorizedRequest(for: url)),
            let rate = try? decoder.decode(ShikimoriUserRate.self, from: data)
        else {
            return nil
        }
        return String(rate.targetId)
    }

    private func multipart(params: [String: String], boundary: String) -> Data? {
        var body = ""
        for (key, value) in params {
            body += "--\(boundary)\r\n"
            body += "Content-Disposition: form-data; name=\"\(key)\"\r\n"
            body += "\r\n"
            body += value
            body += "\r\n"
        }
        body += "--\(boundary)--"
        return body.data(using: .utf8)
    }

    private func statusFromTrack(_ status: TrackStatus) -> String {
        if status == .completed { return "completed" }
        if status == .dropped { return "dropped" }
        if status == .paused { return "on_hold" }
        if status == .planning { return "planned" }
        if status == .reading { return "watching" }
        if status == .rereading { return "rewatching" }
        return ""
    }

    private func statusFromString(_ status: String?) -> TrackStatus {
        switch status {
        case "completed": return .completed
        case "dropped": return .dropped
        case "on_hold": return .paused
        case "planned": return .planning
        case "watching": return .reading
        case "rewatching": return .rereading
        case nil: return .none
        default: return .planning
        }
    }

    private func getUser() async -> String? {
        let key = "Tracker.\(oauth.id).user_id"
        if await store.string(forKey: key) == nil {
            guard
                let url = URL(string: oauth.baseUrl + "/api/users/whoami"),
                let data = try? await requestData(urlRequest: await authorizedRequest(for: url)),
                let resp = try? decoder.decode(ShikimoriUser.self, from: data)
            else {
                return nil
            }
            await store.setString(String(resp.userId), forKey: key)
            return String(resp.userId)
        }
        return await store.string(forKey: key)
    }

    private func requestGraphQL<T: Codable & Sendable, D: Encodable>(_ data: D) async -> GraphQLResponse<T>? {
        guard let url = URL(string: oauth.baseUrl + "/api/graphql") else { return nil }
        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpMethod = "POST"
        request.httpBody = try? encoder.encode(data)
        return try? await network.object(from: request)
    }

    private func authorizedRequest(for url: URL) async -> URLRequest {
        await oauth.authorizedRequest(for: url, additionalHeaders: ["User-Agent": userAgent])
    }

    @discardableResult
    private func requestData(urlRequest: URLRequest) async throws -> Data {
        var (data, response) = try await network.data(for: urlRequest)
        let statusCode = (response as? HTTPURLResponse)?.statusCode

        if await oauth.tokens == nil {
            await oauth.loadTokens()
        }
        let tokenExpired = await oauth.tokens?.expired == true

        if statusCode == 401 || tokenExpired {
            let reloginNeeded = await oauth.checkIfReloginNeeded(trackerName: "Shikimori")
            guard !reloginNeeded else { return data }
            if await refreshAccessToken() != nil {
                let retryUrl = URL(string: oauth.baseUrl + "/oauth/token")!
                let newRequest = await authorizedRequest(for: retryUrl)
                if let newAuthorization = newRequest.value(forHTTPHeaderField: "Authorization") {
                    var retryRequest = urlRequest
                    retryRequest.setValue(newAuthorization, forHTTPHeaderField: "Authorization")
                    retryRequest.setValue(userAgent, forHTTPHeaderField: "User-Agent")
                    (data, _) = try await network.data(for: retryRequest)
                }
            }
        }
        return data
    }
}
