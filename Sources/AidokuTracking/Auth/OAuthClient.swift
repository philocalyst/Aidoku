//
//  OAuthClient.swift
//  AidokuTracking
//

import Foundation

public enum OAuthCodeChallengeMethod: String, Sendable, Equatable {
    case none
    case plain
    case s256 = "S256"
}

/// OAuth2 client with optional PKCE. Actor-isolated for token mutation safety.
public actor OAuthClient {
    public nonisolated let id: String
    public nonisolated let clientId: String
    public nonisolated let clientSecret: String?
    public nonisolated let baseUrl: String
    public nonisolated let challengeMethod: OAuthCodeChallengeMethod

    public private(set) var codeVerifier = ""
    public private(set) var tokens: OAuthResponse?

    private let network: any NetworkSession
    private let store: any KeyValueStore
    private let reloginNotifier: any ReloginNotifier

    public init(
        id: String,
        clientId: String,
        clientSecret: String? = nil,
        baseUrl: String,
        challengeMethod: OAuthCodeChallengeMethod = .plain,
        network: any NetworkSession = URLSessionNetworkSession(),
        store: any KeyValueStore,
        reloginNotifier: any ReloginNotifier = NoOpReloginNotifier()
    ) {
        self.id = id
        self.clientId = clientId
        self.clientSecret = clientSecret
        self.baseUrl = baseUrl
        self.challengeMethod = challengeMethod
        self.network = network
        self.store = store
        self.reloginNotifier = reloginNotifier
    }

    public func getAuthenticationUrl(
        responseType: String = "code",
        path: String = "/authorize",
        redirectUri: String? = nil,
        extraQueryItems: [String: String]? = nil
    ) -> URL? {
        guard let url = URL(string: baseUrl + path) else { return nil }
        var components = URLComponents(url: url, resolvingAgainstBaseURL: true)
        var queryItems = [
            URLQueryItem(name: "client_id", value: clientId),
            URLQueryItem(name: "response_type", value: responseType)
        ]
        if let redirectUri {
            queryItems.append(URLQueryItem(name: "redirect_uri", value: redirectUri))
        }
        if challengeMethod != .none {
            queryItems.append(URLQueryItem(name: "code_challenge", value: generatePkceChallenge(method: challengeMethod)))
            queryItems.append(URLQueryItem(name: "code_challenge_method", value: challengeMethod.rawValue))
        }
        if let extraQueryItems {
            for (key, value) in extraQueryItems {
                queryItems.append(URLQueryItem(name: key, value: value))
            }
        }
        components?.queryItems = queryItems
        return components?.url
    }

    // MARK: - Tokens

    public func getAccessToken(authCode: String, redirectUri: String? = nil) async -> OAuthResponse? {
        guard let url = URL(string: baseUrl + "/token") else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        var body = [
            "grant_type": "authorization_code",
            "client_id": clientId,
            "code": authCode
        ]
        if challengeMethod != .none {
            body["code_verifier"] = codeVerifier
        }
        if let redirectUri {
            body["redirect_uri"] = redirectUri
        }
        request.httpBody = body.percentEncoded()
        tokens = try? await network.object(from: request)
        return tokens
    }

    public func loadTokens() async {
        if let data = await store.data(forKey: "Tracker.\(id).oauth") {
            tokens = (try? JSONDecoder().decode(OAuthResponse.self, from: data)) ?? OAuthResponse()
        } else {
            tokens = OAuthResponse()
        }
    }

    public func saveTokens() async {
        await store.setData(try? JSONEncoder().encode(tokens), forKey: "Tracker.\(id).oauth")
    }

    public func setTokens(_ response: OAuthResponse?) async {
        tokens = response
        await saveTokens()
    }

    public func authorizedRequest(for url: URL, additionalHeaders: [String: String]? = nil) async -> URLRequest {
        if tokens == nil {
            await loadTokens()
        }

        var request = URLRequest(url: url)
        request.addValue(
            "\(tokens?.tokenType ?? "Bearer") \(tokens?.accessToken ?? "")",
            forHTTPHeaderField: "Authorization"
        )
        if let additionalHeaders {
            for (key, value) in additionalHeaders {
                request.addValue(value, forHTTPHeaderField: key)
            }
        }
        return request
    }

    // MARK: - PKCE

    @discardableResult
    public func generatePkceVerifier() -> String {
        codeVerifier = PKCE.randomVerifier()
        return codeVerifier
    }

    public func generatePkceChallenge(method: OAuthCodeChallengeMethod) -> String {
        switch method {
        case .plain:
            return generatePkceVerifier()
        case .s256:
            let verifier = generatePkceVerifier()
            return PKCE.challenge(verifier: verifier, method: .s256)
        case .none:
            return ""
        }
    }

    // MARK: - Relogin

    public func checkIfReloginNeeded(trackerName: String) async -> Bool {
        if tokens == nil {
            await loadTokens()
        }
        guard tokens?.refreshToken != nil else {
            await showReloginAlert(trackerName: trackerName)
            return true
        }
        return false
    }

    public func showReloginAlert(trackerName: String) async {
        if tokens == nil {
            await loadTokens()
        }
        guard var tokens else { return }
        if !tokens.askedForRefresh {
            tokens.askedForRefresh = true
            await setTokens(tokens)
            await reloginNotifier.notifyReloginNeeded(trackerName: trackerName)
        }
    }
}
