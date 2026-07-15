//
//  ServerAuthProvider.swift
//  AidokuTracking
//

import AidokuDomain
import Foundation

/// Auth + config for self-hosted sources (Komga, Kavita, Suwayomi).
public protocol ServerAuthProvider: Sendable {
    /// Basic auth header, bearer token, or cookie value for `sourceKey`.
    func authorization(for sourceKey: String) async -> ServerAuthorization?
    /// Configured server base URL (with trailing slash).
    func serverURL(for sourceKey: String) async throws -> URL
    /// Whether tracking is disabled for this source instance.
    func isTrackingDisabled(sourceKey: String) async -> Bool
    /// Prefer chapter numbers over volumes (Komga).
    func useChapters(sourceKey: String) async -> Bool
    /// Chapter display mode for progress mapping.
    func chapterDisplayMode(sourceKey: String, mangaKey: String) async -> ChapterTitleDisplayMode
    /// Optional API key (Kavita).
    func apiKey(for sourceKey: String) async -> String?
}

public enum ServerAuthorization: Sendable, Equatable {
    case basic(username: String, password: String)
    case bearer(token: String)
    case cookie(String)
    case header(name: String, value: String)

    public func apply(to request: inout URLRequest) {
        switch self {
        case let .basic(username, password):
            let encoded = Data("\(username):\(password)".utf8).base64EncodedString()
            request.setValue("Basic \(encoded)", forHTTPHeaderField: "Authorization")
        case let .bearer(token):
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        case let .cookie(value):
            request.setValue(value, forHTTPHeaderField: "Cookie")
        case let .header(name, value):
            request.setValue(value, forHTTPHeaderField: name)
        }
    }
}

public enum ServerAuthError: Error, Sendable {
    case notLoggedIn
    case noServerConfigured
    case invalidServerURL
}

/// Empty provider (enhanced trackers that need servers will fail gracefully).
public struct EmptyServerAuthProvider: ServerAuthProvider {
    public init() {}

    public func authorization(for sourceKey: String) async -> ServerAuthorization? { nil }
    public func serverURL(for sourceKey: String) async throws -> URL {
        throw ServerAuthError.noServerConfigured
    }
    public func isTrackingDisabled(sourceKey: String) async -> Bool { false }
    public func useChapters(sourceKey: String) async -> Bool { false }
    public func chapterDisplayMode(sourceKey: String, mangaKey: String) async -> ChapterTitleDisplayMode {
        .default
    }
    public func apiKey(for sourceKey: String) async -> String? { nil }
}
