//
//  NullOAuthSession.swift
//  AidokuPlatform
//

import Foundation

/// Test double that returns a canned callback URL.
public actor NullOAuthSession: OAuthSessionService {
    public var callbackURL: URL?
    public var error: PlatformError?
    public private(set) var lastStartedURL: URL?
    public private(set) var cancelled = false

    public init(callbackURL: URL? = nil, error: PlatformError? = nil) {
        self.callbackURL = callbackURL
        self.error = error
    }

    public func start(url: URL, callbackScheme: String) async throws -> URL {
        lastStartedURL = url
        cancelled = false
        if let error {
            throw error
        }
        if let callbackURL {
            return callbackURL
        }
        throw PlatformError.oauth("NullOAuthSession has no callbackURL configured")
    }

    public func cancel() async {
        cancelled = true
    }

    public func setCallbackURL(_ url: URL?) {
        callbackURL = url
    }
}
