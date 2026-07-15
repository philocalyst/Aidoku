//
//  OAuthSessionService.swift
//  AidokuPlatform
//
//  Platform browser open + callback URL wait (async).
//

import Foundation

/// Starts an OAuth / external-browser auth flow and waits for the callback URL.
public protocol OAuthSessionService: Sendable {
    /// Open `url` in a platform auth session or external browser and wait for a callback
    /// matching `callbackScheme` (URL scheme without `://`).
    func start(url: URL, callbackScheme: String) async throws -> URL

    /// Cancel any in-flight session.
    func cancel() async
}

/// Options for browser-based OAuth.
public struct OAuthSessionOptions: Sendable, Equatable {
    public var prefersEphemeralSession: Bool
    public var timeout: TimeInterval?

    public init(prefersEphemeralSession: Bool = false, timeout: TimeInterval? = nil) {
        self.prefersEphemeralSession = prefersEphemeralSession
        self.timeout = timeout
    }
}
