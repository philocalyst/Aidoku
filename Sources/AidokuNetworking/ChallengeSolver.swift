//
//  ChallengeSolver.swift
//  AidokuNetworking
//

import Foundation

// MARK: - Challenge model

/// Kind of bot-management / interstitial challenge.
public enum ChallengeKind: String, Sendable, Hashable, Codable {
    case cloudflare
    case unknown
}

/// A challenge discovered while performing a network request.
public struct NetworkChallenge: Sendable, Hashable {
    public let kind: ChallengeKind
    public let request: NetworkRequest
    public let response: NetworkResponse

    public init(kind: ChallengeKind, request: NetworkRequest, response: NetworkResponse) {
        self.kind = kind
        self.request = request
        self.response = response
    }
}

/// Result of successfully solving a challenge.
public struct ChallengeSolution: Sendable, Hashable {
    /// Cookies obtained while solving (e.g. `cf_clearance`).
    public var cookies: [NetworkCookie]
    /// Optional headers to merge into the follow-up request (e.g. WebView UA).
    public var headers: [String: String]

    public init(cookies: [NetworkCookie], headers: [String: String] = [:]) {
        self.cookies = cookies
        self.headers = headers
    }
}

// MARK: - Solver protocol

/// Solves bot-management challenges encountered by `NetworkClient`.
///
/// Implementations must be `Sendable` and **must not** block the cooperative
/// thread pool (no semaphores / `BlockingTask`).
public protocol ChallengeSolver: Sendable {
    /// Attempt to solve `challenge`, returning cookies/headers for a retry.
    func solve(_ challenge: NetworkChallenge) async throws -> ChallengeSolution
}

// MARK: - Null solver

/// Default solver that never succeeds — used when no platform solver is installed.
public struct NullChallengeSolver: ChallengeSolver {
    public init() {}

    public func solve(_ challenge: NetworkChallenge) async throws -> ChallengeSolution {
        throw NetworkError.challengeFailed(
            kind: challenge.kind.rawValue,
            reason: "No challenge solver configured"
        )
    }
}

// MARK: - WebView solver contract

/// Platform WebView-backed challenge solver contract.
///
/// **This package does not provide an implementation.** Apple targets should
/// supply a `WKWebView`-based type conforming to this protocol; other platforms
/// may use an embedded browser or leave `NullChallengeSolver` installed.
///
/// Requirements for implementors:
/// - Async-only API (no `semaphore.wait`, no `BlockingTask`)
/// - Extract clearance cookies (e.g. `cf_clearance`) and return them as
///   `NetworkCookie` values via `ChallengeSolution`
/// - Do not import WebKit into `AidokuNetworking`
public protocol WebViewChallengeSolver: ChallengeSolver {
    /// Load `request` in a WebView and resolve when clearance cookies appear
    /// (or the user completes an interactive challenge).
    func solveInWebView(
        request: NetworkRequest,
        response: NetworkResponse
    ) async throws -> ChallengeSolution
}

extension WebViewChallengeSolver {
    public func solve(_ challenge: NetworkChallenge) async throws -> ChallengeSolution {
        try await solveInWebView(request: challenge.request, response: challenge.response)
    }
}
