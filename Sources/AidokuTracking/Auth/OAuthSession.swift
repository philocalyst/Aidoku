//
//  OAuthSession.swift
//  AidokuTracking
//

import Foundation

/// Platform-agnostic OAuth browser session (no ASWebAuthenticationSession hard dependency).
///
/// Host apps inject a concrete implementation that presents a browser / web view and
/// returns the callback URL once the user finishes authentication.
public protocol OAuthSession: Sendable {
    /// Present `url` to the user and return the redirect callback matching `callbackScheme`.
    func authenticate(url: URL, callbackScheme: String) async throws -> URL
}

public enum OAuthSessionError: Error, Sendable, Equatable {
    case cancelled
    case failed(String)
}

/// Records auth attempts for unit tests.
public actor MockOAuthSession: OAuthSession {
    public var lastURL: URL?
    public var lastScheme: String?
    public var result: Result<URL, Error>

    public init(result: Result<URL, Error> = .failure(OAuthSessionError.cancelled)) {
        self.result = result
    }

    public func authenticate(url: URL, callbackScheme: String) async throws -> URL {
        lastURL = url
        lastScheme = callbackScheme
        switch result {
        case let .success(callback): return callback
        case let .failure(error): throw error
        }
    }

    public func setResult(_ result: Result<URL, Error>) {
        self.result = result
    }
}
