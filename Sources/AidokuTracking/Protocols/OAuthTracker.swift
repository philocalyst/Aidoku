//
//  OAuthTracker.swift
//  AidokuTracking
//

import Foundation

/// Tracker that authenticates via OAuth.
public protocol OAuthTracker: Tracker {
    /// Host component of the oauth callback url, e.g. `host` in `aidoku://host`.
    var callbackHost: String { get }
    /// Associate OAuth client.
    var oauthClient: OAuthClient { get }

    /// URL used to authenticate with the provider.
    func getAuthenticationUrl() async -> URL?

    /// Handle the redirect after the user authenticates.
    func handleAuthenticationCallback(url: URL) async

    /// Read the stored access token (convenience).
    func accessToken() async -> String?

    /// Persist the access token (convenience).
    func setAccessToken(_ token: String?) async
}

extension OAuthTracker {
    public var isLoggedIn: Bool {
        get async {
            await accessToken() != nil
        }
    }

    public func getAuthenticationUrl() async -> URL? {
        await oauthClient.getAuthenticationUrl()
    }

    public func logout() async throws {
        await setAccessToken(nil)
        await oauthClient.setTokens(nil)
    }
}
