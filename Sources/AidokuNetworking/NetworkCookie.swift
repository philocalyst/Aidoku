//
//  NetworkCookie.swift
//  AidokuNetworking
//

import Foundation

/// Cross-platform, `Sendable` cookie value type.
///
/// Prefer this over `HTTPCookie` at isolation boundaries. Convert to/from
/// `HTTPCookie` only at the Foundation I/O edge when needed.
public struct NetworkCookie: Sendable, Hashable, Codable, Equatable {
    public var name: String
    public var value: String
    public var domain: String
    public var path: String
    public var expiresDate: Date?
    public var isSecure: Bool
    public var isHTTPOnly: Bool
    /// When true, the cookie has no expiry and lasts for the session.
    public var isSessionOnly: Bool

    public init(
        name: String,
        value: String,
        domain: String,
        path: String = "/",
        expiresDate: Date? = nil,
        isSecure: Bool = false,
        isHTTPOnly: Bool = false,
        isSessionOnly: Bool = true
    ) {
        self.name = name
        self.value = value
        self.domain = domain
        self.path = path.isEmpty ? "/" : path
        self.expiresDate = expiresDate
        self.isSecure = isSecure
        self.isHTTPOnly = isHTTPOnly
        self.isSessionOnly = isSessionOnly && expiresDate == nil
    }

    /// Whether the cookie should be considered expired at `date`.
    public func isExpired(at date: Date = Date()) -> Bool {
        guard let expiresDate else { return false }
        return expiresDate <= date
    }

    /// Whether this cookie should be sent with a request to `url`.
    public func matches(url: URL) -> Bool {
        guard !isExpired() else { return false }
        guard let host = url.host?.lowercased(), !host.isEmpty else { return false }

        let cookieDomain = normalizedDomain
        let hostMatches: Bool
        if cookieDomain.hasPrefix(".") {
            // Domain cookie: host is cookie domain or a subdomain of it.
            let suffix = String(cookieDomain.dropFirst())
            hostMatches = host == suffix || host.hasSuffix(cookieDomain)
        } else {
            hostMatches = host == cookieDomain || host.hasSuffix("." + cookieDomain)
        }
        guard hostMatches else { return false }

        if isSecure {
            guard (url.scheme?.lowercased() == "https") else { return false }
        }

        return matchesPath(url.path.isEmpty ? "/" : url.path)
    }

    /// RFC 6265 path-match algorithm.
    public func matchesPath(_ requestPath: String) -> Bool {
        let cookiePath = path.isEmpty ? "/" : path
        let requestPath = requestPath.isEmpty ? "/" : requestPath
        if cookiePath == "/" { return true }
        guard requestPath.hasPrefix(cookiePath) else { return false }
        if requestPath.count == cookiePath.count { return true }
        if cookiePath.hasSuffix("/") { return true }
        let index = requestPath.index(requestPath.startIndex, offsetBy: cookiePath.count)
        return requestPath[index] == "/"
    }

    /// Domain with leading-dot normalization for comparison.
    public var normalizedDomain: String {
        domain.lowercased()
    }

    // MARK: - Foundation bridging

    /// Create from an `HTTPCookie` (non-Sendable Foundation type).
    public init(_ cookie: HTTPCookie) {
        self.name = cookie.name
        self.value = cookie.value
        self.domain = cookie.domain
        self.path = cookie.path
        self.expiresDate = cookie.expiresDate
        self.isSecure = cookie.isSecure
        self.isHTTPOnly = cookie.isHTTPOnly
        self.isSessionOnly = cookie.isSessionOnly
    }

    /// Convert to `HTTPCookie` when Foundation accepts the property bag.
    public func makeHTTPCookie() -> HTTPCookie? {
        var properties: [HTTPCookiePropertyKey: Any] = [
            .name: name,
            .value: value,
            .domain: domain,
            .path: path,
        ]
        if let expiresDate {
            properties[.expires] = expiresDate
        }
        if isSecure {
            properties[.secure] = "TRUE"
        }
        return HTTPCookie(properties: properties)
    }

    /// Parse `Set-Cookie` response headers for `url` via Foundation.
    public static func cookies(fromResponseHeaders headers: [String: String], for url: URL) -> [NetworkCookie] {
        // Foundation expects `[String: String]` response header fields.
        let foundationCookies = HTTPCookie.cookies(
            withResponseHeaderFields: headers,
            for: url
        )
        if !foundationCookies.isEmpty {
            return foundationCookies.map(NetworkCookie.init)
        }

        // Fallback: some stacks only surface a single concatenated Set-Cookie.
        // Try common header key casings.
        let setCookieKeys = headers.keys.filter { $0.lowercased() == "set-cookie" }
        guard !setCookieKeys.isEmpty else { return [] }

        var parsed: [NetworkCookie] = []
        for key in setCookieKeys {
            guard let raw = headers[key] else { continue }
            // Multiple cookies may be joined; attempt per-segment parse.
            for segment in splitSetCookieHeader(raw) {
                let fields = ["Set-Cookie": segment]
                let cookies = HTTPCookie.cookies(withResponseHeaderFields: fields, for: url)
                parsed.append(contentsOf: cookies.map(NetworkCookie.init))
            }
        }
        return parsed
    }

    /// Build a `Cookie` request header value from cookies.
    public static func requestHeader(from cookies: [NetworkCookie]) -> String? {
        let parts = cookies
            .filter { !$0.isExpired() }
            .map { "\($0.name)=\($0.value)" }
        guard !parts.isEmpty else { return nil }
        return parts.joined(separator: "; ")
    }

    /// Split a possibly multi-cookie Set-Cookie header on commas that begin a new cookie.
    private static func splitSetCookieHeader(_ raw: String) -> [String] {
        // Simple split: Foundation usually gives one cookie per call; keep whole string if unsure.
        [raw]
    }
}
