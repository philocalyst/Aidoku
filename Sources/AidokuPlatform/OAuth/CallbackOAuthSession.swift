//
//  CallbackOAuthSession.swift
//  AidokuPlatform
//
//  Opens a URL externally and waits for the app to deliver a matching callback.
//  Used on Linux / Windows / as a fallback when ASWebAuthenticationSession is unavailable.
//

import Foundation

/// Browser-open OAuth that completes when ``fulfill(callback:)`` is invoked
/// (e.g. from a custom URL scheme / deep link handler).
public actor CallbackOAuthSession: OAuthSessionService {
    private let openURL: any OpenURLService
    private var pending: CheckedContinuation<URL, Error>?
    private var expectedScheme: String?
    private var timeoutTask: Task<Void, Never>?

    public init(openURL: any OpenURLService) {
        self.openURL = openURL
    }

    public func start(url: URL, callbackScheme: String) async throws -> URL {
        // Cancel any previous wait.
        if let pending {
            pending.resume(throwing: PlatformError.cancelled)
            self.pending = nil
        }
        timeoutTask?.cancel()

        expectedScheme = callbackScheme.lowercased()
        let opened = await openURL.open(url)
        guard opened else {
            throw PlatformError.oauth("Failed to open browser for OAuth")
        }

        return try await withCheckedThrowingContinuation { continuation in
            self.pending = continuation
        }
    }

    /// Deliver a callback URL from the app's deep-link / custom-scheme handler.
    public func fulfill(callback url: URL) {
        guard let expectedScheme else { return }
        guard url.scheme?.lowercased() == expectedScheme else { return }
        timeoutTask?.cancel()
        timeoutTask = nil
        if let pending {
            self.pending = nil
            self.expectedScheme = nil
            pending.resume(returning: url)
        }
    }

    public func cancel() async {
        timeoutTask?.cancel()
        timeoutTask = nil
        expectedScheme = nil
        if let pending {
            self.pending = nil
            pending.resume(throwing: PlatformError.cancelled)
        }
    }

    /// Optional timeout helper.
    public func start(
        url: URL,
        callbackScheme: String,
        timeout: TimeInterval
    ) async throws -> URL {
        timeoutTask?.cancel()
        timeoutTask = Task {
            let ns = UInt64(timeout * 1_000_000_000)
            try? await Task.sleep(nanoseconds: ns)
            await self.failTimeout()
        }
        return try await start(url: url, callbackScheme: callbackScheme)
    }

    private func failTimeout() {
        if let pending {
            self.pending = nil
            expectedScheme = nil
            pending.resume(throwing: PlatformError.oauth("OAuth callback timed out"))
        }
    }
}
