//
//  NetworkRequest.swift
//  AidokuNetworking
//

import Foundation

/// Sendable description of an HTTP request.
public struct NetworkRequest: Sendable, Hashable {
    public var url: URL
    public var method: HTTPMethod
    public var headers: [String: String]
    public var body: Data?
    /// Optional per-request timeout. `nil` uses the session default.
    public var timeout: TimeInterval?
    /// When true (default), `NetworkClient` injects matching cookies from `CookieJar`.
    public var applyCookies: Bool
    /// When true (default), `NetworkClient` may invoke the configured `ChallengeSolver`.
    public var solveChallenges: Bool
    /// When true (default), `NetworkClient` applies the configured `RetryPolicy`.
    public var allowsRetry: Bool
    /// When true (default), `NetworkClient` awaits the shared/`RateLimiter` before sending.
    public var respectsRateLimit: Bool

    public init(
        url: URL,
        method: HTTPMethod = .get,
        headers: [String: String] = [:],
        body: Data? = nil,
        timeout: TimeInterval? = nil,
        applyCookies: Bool = true,
        solveChallenges: Bool = true,
        allowsRetry: Bool = true,
        respectsRateLimit: Bool = true
    ) {
        self.url = url
        self.method = method
        self.headers = headers
        self.body = body
        self.timeout = timeout
        self.applyCookies = applyCookies
        self.solveChallenges = solveChallenges
        self.allowsRetry = allowsRetry
        self.respectsRateLimit = respectsRateLimit
    }

    // MARK: - Factories

    public static func get(_ url: URL, headers: [String: String] = [:]) -> NetworkRequest {
        NetworkRequest(url: url, method: .get, headers: headers)
    }

    public static func post(_ url: URL, headers: [String: String] = [:], body: Data? = nil) -> NetworkRequest {
        NetworkRequest(url: url, method: .post, headers: headers, body: body)
    }

    public static func head(_ url: URL, headers: [String: String] = [:]) -> NetworkRequest {
        NetworkRequest(url: url, method: .head, headers: headers)
    }

    public static func put(_ url: URL, headers: [String: String] = [:], body: Data? = nil) -> NetworkRequest {
        NetworkRequest(url: url, method: .put, headers: headers, body: body)
    }

    public static func delete(_ url: URL, headers: [String: String] = [:], body: Data? = nil) -> NetworkRequest {
        NetworkRequest(url: url, method: .delete, headers: headers, body: body)
    }

    // MARK: - Mutation helpers

    public func withHeader(_ name: String, _ value: String) -> NetworkRequest {
        var copy = self
        copy.headers[name] = value
        return copy
    }

    public func withHeaders(_ headers: [String: String]) -> NetworkRequest {
        var copy = self
        for (key, value) in headers {
            copy.headers[key] = value
        }
        return copy
    }

    public func withBody(_ body: Data?) -> NetworkRequest {
        var copy = self
        copy.body = body
        return copy
    }

    public func withMethod(_ method: HTTPMethod) -> NetworkRequest {
        var copy = self
        copy.method = method
        return copy
    }

    /// Header value lookup (case-insensitive key match).
    public func value(forHeader name: String) -> String? {
        if let direct = headers[name] { return direct }
        let lower = name.lowercased()
        return headers.first { $0.key.lowercased() == lower }?.value
    }

    /// Convert to a Foundation `URLRequest`.
    public func toURLRequest() -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method.rawValue
        for (key, value) in headers {
            request.setValue(value, forHTTPHeaderField: key)
        }
        request.httpBody = body
        if let timeout {
            request.timeoutInterval = timeout
        }
        return request
    }

    /// Build from a Foundation `URLRequest`.
    public init(urlRequest: URLRequest) {
        self.url = urlRequest.url ?? URL(string: "about:blank")!
        self.method = HTTPMethod(rawValue: urlRequest.httpMethod ?? "GET") ?? .get
        var headerMap: [String: String] = [:]
        if let fields = urlRequest.allHTTPHeaderFields {
            headerMap = fields
        }
        self.headers = headerMap
        self.body = urlRequest.httpBody
        self.timeout = urlRequest.timeoutInterval
        self.applyCookies = true
        self.solveChallenges = true
        self.allowsRetry = true
        self.respectsRateLimit = true
    }
}
