//
//  CookieJar.swift
//  AidokuNetworking
//

import Foundation

/// Actor-owned cookie store that works on all Aidoku platforms.
///
/// Unlike `HTTPCookieStorage.shared`, this jar is fully in-memory, `Sendable`-safe,
/// and does not depend on platform cookie databases (important on Linux/Windows).
public actor CookieJar {
    public static let shared = CookieJar()

    /// Cookies keyed by `(domain.lowercased(), path, name)`.
    private var storage: [CookieKey: NetworkCookie] = [:]

    public init() {}

    // MARK: - Query

    /// Cookies that should be sent with a request to `url`.
    public func cookies(for url: URL) -> [NetworkCookie] {
        pruneExpired()
        return storage.values.filter { $0.matches(url: url) }
    }

    /// All non-expired cookies currently held.
    public func allCookies() -> [NetworkCookie] {
        pruneExpired()
        return Array(storage.values)
    }

    /// `Cookie` header value for `url`, or `nil` when empty.
    public func cookieHeader(for url: URL) -> String? {
        NetworkCookie.requestHeader(from: cookies(for: url))
    }

    // MARK: - Mutation

    public func setCookie(_ cookie: NetworkCookie) {
        guard !cookie.isExpired() else {
            storage.removeValue(forKey: CookieKey(cookie))
            return
        }
        storage[CookieKey(cookie)] = cookie
    }

    public func setCookies(_ cookies: [NetworkCookie]) {
        for cookie in cookies {
            setCookie(cookie)
        }
    }

    public func setCookies(_ cookies: [NetworkCookie], for url: URL) {
        for var cookie in cookies {
            if cookie.domain.isEmpty, let host = url.host {
                cookie.domain = host
            }
            if cookie.path.isEmpty {
                cookie.path = "/"
            }
            setCookie(cookie)
        }
    }

    public func deleteCookie(_ cookie: NetworkCookie) {
        storage.removeValue(forKey: CookieKey(cookie))
    }

    public func deleteCookies(for url: URL) {
        let matching = cookies(for: url)
        for cookie in matching {
            deleteCookie(cookie)
        }
    }

    public func removeAll() {
        storage.removeAll()
    }

    /// Ingest `Set-Cookie` headers from a response for `url`.
    public func storeFromResponseHeaders(_ headers: [String: String], for url: URL) {
        let cookies = NetworkCookie.cookies(fromResponseHeaders: headers, for: url)
        setCookies(cookies, for: url)
    }

    /// Ingest cookies from a `NetworkResponse`.
    public func storeFromResponse(_ response: NetworkResponse) {
        guard let url = response.url else { return }
        storeFromResponseHeaders(response.headers, for: url)
    }

    /// Replace a named cookie for a URL (e.g. rotating `cf_clearance`).
    public func replaceCookie(named name: String, with cookie: NetworkCookie, for url: URL) {
        for existing in cookies(for: url) where existing.name == name {
            deleteCookie(existing)
        }
        setCookie(cookie)
    }

    // MARK: - Request decoration

    /// Merge jar cookies into a request's `Cookie` header without dropping caller cookies.
    public func applyingCookies(to request: NetworkRequest) -> NetworkRequest {
        guard request.applyCookies else { return request }
        guard let jarHeader = cookieHeader(for: request.url) else { return request }

        var request = request
        if let existing = request.value(forHeader: "Cookie"), !existing.isEmpty {
            request.headers["Cookie"] = existing + "; " + jarHeader
        } else {
            request.headers["Cookie"] = jarHeader
        }
        return request
    }

    // MARK: - Private

    private func pruneExpired() {
        let expiredKeys = storage.compactMap { key, cookie in
            cookie.isExpired() ? key : nil
        }
        for key in expiredKeys {
            storage.removeValue(forKey: key)
        }
    }
}

// MARK: - Key

private struct CookieKey: Hashable, Sendable {
    let domain: String
    let path: String
    let name: String

    init(_ cookie: NetworkCookie) {
        self.domain = cookie.domain.lowercased()
        self.path = cookie.path
        self.name = cookie.name
    }
}
