//
//  NullChallengeWebView.swift
//  AidokuPlatform
//

import Foundation

/// Challenge host that returns a canned result or fails.
public actor NullChallengeWebView: ChallengeWebViewHosting {
    public var result: ChallengeWebViewResult?
    public var error: PlatformError?
    public private(set) var presentCount = 0
    public private(set) var dismissed = false

    public init(result: ChallengeWebViewResult? = nil, error: PlatformError? = nil) {
        self.result = result
        self.error = error
    }

    public func presentChallenge(
        request: ChallengeWebViewRequest,
        isComplete: @escaping @Sendable (URL) -> Bool
    ) async throws -> ChallengeWebViewResult {
        presentCount += 1
        if let error { throw error }
        if let result { return result }
        if let url = request.urlRequest.url, isComplete(url) {
            return ChallengeWebViewResult(finalURL: url)
        }
        throw PlatformError.webView("NullChallengeWebView has no result configured")
    }

    public func dismiss() async {
        dismissed = true
    }
}
