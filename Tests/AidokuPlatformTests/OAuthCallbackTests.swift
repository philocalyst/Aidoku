//
//  OAuthCallbackTests.swift
//  AidokuPlatformTests
//

import AidokuPlatform
import XCTest

final class OAuthCallbackTests: XCTestCase {
    func testCallbackOAuthSessionFulfill() async throws {
        let open = RecordingOpenURLService()
        let session = CallbackOAuthSession(openURL: open)

        let startTask = Task {
            try await session.start(
                url: URL(string: "https://example.com/authorize")!,
                callbackScheme: "aidoku"
            )
        }

        // Allow start to register continuation.
        try await Task.sleep(nanoseconds: 50_000_000)

        let opened = await open.lastURL
        XCTAssertEqual(opened?.host, "example.com")

        let callback = URL(string: "aidoku://auth?code=xyz")!
        await session.fulfill(callback: callback)

        let result = try await startTask.value
        XCTAssertEqual(result, callback)
    }

    func testCallbackOAuthSessionCancel() async {
        let session = CallbackOAuthSession(openURL: AlwaysOpenURLService())
        let startTask = Task {
            try await session.start(
                url: URL(string: "https://example.com/authorize")!,
                callbackScheme: "aidoku"
            )
        }
        try? await Task.sleep(nanoseconds: 50_000_000)
        await session.cancel()

        do {
            _ = try await startTask.value
            XCTFail("Expected cancel")
        } catch let error as PlatformError {
            XCTAssertEqual(error, .cancelled)
        } catch {
            XCTFail("Unexpected \(error)")
        }
    }

    func testCallbackIgnoresWrongScheme() async throws {
        let session = CallbackOAuthSession(openURL: AlwaysOpenURLService())
        let startTask = Task {
            try await session.start(
                url: URL(string: "https://example.com/authorize")!,
                callbackScheme: "aidoku"
            )
        }
        try await Task.sleep(nanoseconds: 50_000_000)
        await session.fulfill(callback: URL(string: "other://auth")!)
        await session.fulfill(callback: URL(string: "aidoku://ok")!)
        let result = try await startTask.value
        XCTAssertEqual(result.scheme, "aidoku")
    }
}

private actor RecordingOpenURLService: OpenURLService {
    private(set) var lastURL: URL?

    func open(_ url: URL) async -> Bool {
        lastURL = url
        return true
    }
}

private struct AlwaysOpenURLService: OpenURLService {
    func open(_ url: URL) async -> Bool { true }
}
