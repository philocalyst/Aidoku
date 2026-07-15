//
//  UserAgentService.swift
//  AidokuNetworking
//

import Foundation

/// Async-only user-agent provider.
///
/// Unlike the legacy `UserAgentProvider`, this service never blocks threads,
/// never uses `WKWebView`, and never uses `BlockingTask`. Platforms may inject
/// an optional async provider (e.g. a WebView-backed UA fetch on Apple targets).
public actor UserAgentService {
    public static let shared = UserAgentService()

    /// Desktop Safari-like default used when no provider is injected.
    /// Chosen for broad source compatibility without requiring WebKit.
    public static let defaultUserAgent =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"

    private var defaultUA: String
    private var cached: String?
    private var provider: (@Sendable () async -> String)?
    private var inFlight: Task<String, Never>?

    public init(defaultUserAgent: String = UserAgentService.defaultUserAgent) {
        self.defaultUA = defaultUserAgent
    }

    /// Current default string used when the provider is absent or fails.
    public var defaultUserAgent: String {
        defaultUA
    }

    /// Replace the fallback UA string (does not clear a successful provider cache).
    public func setDefaultUserAgent(_ value: String) {
        defaultUA = value
        if provider == nil {
            cached = value
        }
    }

    /// Inject an optional async provider (e.g. platform WebView UA).
    /// Passing `nil` clears the provider and cache falls back to the default string.
    public func setProvider(_ provider: (@Sendable () async -> String)?) {
        self.provider = provider
        self.cached = nil
        self.inFlight?.cancel()
        self.inFlight = nil
    }

    /// Seed the cache directly (useful for tests and platform bootstrap).
    public func setCachedUserAgent(_ value: String) {
        cached = value
    }

    /// Clear any cached provider result.
    public func clearCache() {
        cached = nil
        inFlight?.cancel()
        inFlight = nil
    }

    /// Resolve the user agent string asynchronously.
    public func getUserAgent() async -> String {
        if let cached {
            return cached
        }

        guard let provider else {
            return defaultUA
        }

        if let inFlight {
            return await inFlight.value
        }

        let task = Task<String, Never> {
            let value = await provider()
            return value.isEmpty ? await self.fallbackDefault() : value
        }
        inFlight = task
        let value = await task.value
        // Only cache if this task is still current.
        if !Task.isCancelled {
            cached = value
        }
        inFlight = nil
        return value
    }

    /// Apply `User-Agent` to a request when the header is missing.
    public func applyingUserAgent(to request: NetworkRequest) async -> NetworkRequest {
        if request.value(forHeader: "User-Agent") != nil {
            return request
        }
        let ua = await getUserAgent()
        return request.withHeader("User-Agent", ua)
    }

    private func fallbackDefault() -> String {
        defaultUA
    }
}
