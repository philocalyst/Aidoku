//
//  SuwayomiHelper.swift
//  AidokuSources
//

import Foundation

struct SuwayomiHelper: Sendable {
    let sourceKey: String
    let network: any NetworkClient
    let settings: any SettingsStore

    func authorize(headers: inout [String: String]) async {
        if let cookie = await settings.getString("\(sourceKey).cookie") {
            headers["Cookie"] = cookie
        } else if let token = await settings.getString("\(sourceKey).token") {
            headers["Authorization"] = "Bearer \(token)"
        } else if
            let username = await settings.getString("\(sourceKey).login.username"),
            let password = await settings.getString("\(sourceKey).login.password")
        {
            let auth = Data("\(username):\(password)".utf8).base64EncodedString()
            headers["Authorization"] = "Basic \(auth)"
        }
    }

    func getConfiguredServer() async throws -> URL {
        guard let server = await settings.getString("\(sourceKey).server")?.urlWithTrailingSlash() else {
            throw SourceError.message("NO_SERVER_CONFIGURED")
        }
        return server
    }

    func request<T: Decodable & Sendable, U: Encodable>(body: U) async throws -> T {
        let data = try await graphqlData(body: body)
        return try JSONDecoder().decode(T.self, from: data)
    }

    private func graphqlData<U: Encodable>(body: U) async throws -> Data {
        guard let url = URL(string: "api/graphql", relativeTo: try await getConfiguredServer()) else {
            throw SourceError.message("INVALID_SERVER_URL")
        }
        var headers = [
            "Accept": "application/json",
            "Content-Type": "application/json",
        ]
        await authorize(headers: &headers)
        let encoded = try JSONEncoder().encode(body)
        let response: NetworkResponse
        do {
            response = try await network.data(for: NetworkRequest(
                url: url,
                method: .post,
                headers: headers,
                body: encoded
            ))
        } catch {
            throw SourceError.networkError
        }
        if let errorResponse = try? JSONDecoder().decode(SuwayomiGraphQLErrorResponse.self, from: response.data),
           errorResponse.errors.contains(where: { $0.message.localizedCaseInsensitiveContains("Unauthorized") }) {
            throw SourceError.message("NOT_LOGGED_IN")
        }
        return response.data
    }
}
