//
//  MyAnimeListApi.swift
//  AidokuTracking
//

import Foundation

public actor MyAnimeListApi {
    private let decoder = JSONDecoder()
    private let network: any NetworkSession
    let baseApiUrl = "https://api.myanimelist.net/v2"

    public nonisolated let oauth: OAuthClient

    public init(
        network: any NetworkSession = URLSessionNetworkSession(),
        store: any KeyValueStore,
        reloginNotifier: any ReloginNotifier = NoOpReloginNotifier()
    ) {
        self.network = network
        self.oauth = OAuthClient(
            id: "myanimelist",
            clientId: "50cc1b37e2af29f668b087485ba46a46",
            baseUrl: "https://myanimelist.net/v1/oauth2",
            challengeMethod: .plain,
            network: network,
            store: store,
            reloginNotifier: reloginNotifier
        )
    }

    public func refreshAccessToken() async -> OAuthResponse? {
        guard let refreshToken = await oauth.tokens?.refreshToken else { return nil }
        guard let url = URL(string: oauth.baseUrl + "/token") else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = [
            "client_id": oauth.clientId,
            "refresh_token": refreshToken,
            "grant_type": "refresh_token"
        ].percentEncoded()
        let response: OAuthResponse? = try? await network.object(from: request)
        await oauth.setTokens(response)
        return response
    }

    private func requestData(urlRequest: URLRequest) async throws -> Data {
        var (data, response) = try await network.data(for: urlRequest)
        let statusCode = (response as? HTTPURLResponse)?.statusCode

        if await oauth.tokens == nil {
            await oauth.loadTokens()
        }
        let tokenExpired = await oauth.tokens?.expired == true

        if statusCode == 400 || statusCode == 401 || statusCode == 403 || tokenExpired {
            let reloginNeeded = await oauth.checkIfReloginNeeded(trackerName: "MyAnimeList")
            guard !reloginNeeded else { return data }

            if await refreshAccessToken() != nil {
                let newAuthorization = await oauth.authorizedRequest(for: URL(string: oauth.baseUrl + "/token")!)
                    .value(forHTTPHeaderField: "Authorization")
                if let newAuthorization {
                    var newRequest = urlRequest
                    newRequest.setValue(newAuthorization, forHTTPHeaderField: "Authorization")
                    (data, _) = try await network.data(for: newRequest)
                }
            }
        }
        return data
    }

    private func requestData(url: URL) async throws -> Data {
        try await requestData(urlRequest: await oauth.authorizedRequest(for: url))
    }

    private func request<T: Codable>(url: URL) async throws -> T {
        try decoder.decode(T.self, from: try await requestData(url: url))
    }

    public func search(query: String) async -> MyAnimeListSearchResponse? {
        guard var url = URL(string: baseApiUrl + "/manga") else { return nil }
        url.queryParameters = [
            "q": query.take(first: 64),
            "nsfw": "true"
        ]
        return try? await self.request(url: url)
    }

    public func getMangaDetails(id: Int) async -> MyAnimeListManga? {
        guard var url = URL(string: baseApiUrl + "/manga/\(id)") else { return nil }
        url.queryParameters = [
            "fields": "id,title,synopsis,num_chapters,main_picture,status,media_type,start_date,my_list_status"
        ]
        return try? await self.request(url: url)
    }

    public func getMangaWithStatus(id: Int) async -> MyAnimeListManga? {
        guard var url = URL(string: baseApiUrl + "/manga/\(id)") else { return nil }
        url.queryParameters = [
            "fields": "num_volumes,num_chapters,my_list_status"
        ]
        return try? await self.request(url: url)
    }

    public func getMangaStatus(id: Int) async -> MyAnimeListMangaStatus? {
        guard var url = URL(string: baseApiUrl + "/manga/\(id)") else { return nil }
        url.queryParameters = ["fields": "my_list_status"]
        return (try? await self.request(url: url) as MyAnimeListManga)?.myListStatus
    }

    public func updateMangaStatus(id: Int, status: MyAnimeListMangaStatus) async {
        guard let url = URL(string: baseApiUrl + "/manga/\(id)/my_list_status") else { return }
        var request = await oauth.authorizedRequest(for: url)
        request.httpMethod = "PATCH"
        request.httpBody = status.percentEncoded()
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        _ = try? await self.requestData(urlRequest: request)
    }
}
