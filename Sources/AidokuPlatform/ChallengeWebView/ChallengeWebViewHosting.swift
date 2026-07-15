//
//  ChallengeWebViewHosting.swift
//  AidokuPlatform
//
//  Protocol for hosting a challenge / Cloudflare-style WebView.
//  WKWebView implementation is Apple-only.
//

import Foundation

/// Result of a completed challenge WebView session.
public struct ChallengeWebViewResult: Sendable, Equatable {
    public let finalURL: URL?
    public let cookies: [ChallengeCookie]
    public let userAgent: String?
    public let html: String?

    public init(
        finalURL: URL?,
        cookies: [ChallengeCookie] = [],
        userAgent: String? = nil,
        html: String? = nil
    ) {
        self.finalURL = finalURL
        self.cookies = cookies
        self.userAgent = userAgent
        self.html = html
    }
}

/// Sendable cookie snapshot (avoids non-Sendable HTTPCookie across isolation).
public struct ChallengeCookie: Sendable, Equatable, Hashable {
    public var name: String
    public var value: String
    public var domain: String
    public var path: String
    public var isSecure: Bool
    public var expiresDate: Date?

    public init(
        name: String,
        value: String,
        domain: String,
        path: String = "/",
        isSecure: Bool = false,
        expiresDate: Date? = nil
    ) {
        self.name = name
        self.value = value
        self.domain = domain
        self.path = path
        self.isSecure = isSecure
        self.expiresDate = expiresDate
    }

    public init(httpCookie: HTTPCookie) {
        self.name = httpCookie.name
        self.value = httpCookie.value
        self.domain = httpCookie.domain
        self.path = httpCookie.path
        self.isSecure = httpCookie.isSecure
        self.expiresDate = httpCookie.expiresDate
    }

    public func asHTTPCookie() -> HTTPCookie? {
        var properties: [HTTPCookiePropertyKey: Any] = [
            .name: name,
            .value: value,
            .domain: domain,
            .path: path
        ]
        if isSecure {
            properties[.secure] = "TRUE"
        }
        if let expiresDate {
            properties[.expires] = expiresDate
        }
        return HTTPCookie(properties: properties)
    }
}

/// Configuration for a challenge presentation.
public struct ChallengeWebViewRequest: Sendable {
    public var urlRequest: URLRequest
    public var timeout: TimeInterval
    public var userAgent: String?
    /// When this returns true for a navigation URL, the session completes successfully.
    public var completionURLPredicateDescription: String

    public init(
        urlRequest: URLRequest,
        timeout: TimeInterval = 60,
        userAgent: String? = nil,
        completionURLPredicateDescription: String = "challenge cleared"
    ) {
        self.urlRequest = urlRequest
        self.timeout = timeout
        self.userAgent = userAgent
        self.completionURLPredicateDescription = completionURLPredicateDescription
    }
}

/// Hosts a WebView to pass bot challenges (Cloudflare, CAPTCHA, etc.).
public protocol ChallengeWebViewHosting: Sendable {
    /// Present (or run headless) a WebView that loads `request` until `isComplete` is true.
    func presentChallenge(
        request: ChallengeWebViewRequest,
        isComplete: @escaping @Sendable (URL) -> Bool
    ) async throws -> ChallengeWebViewResult

    /// Dismiss any visible challenge UI.
    func dismiss() async
}
