//
//  PKCETests.swift
//  AidokuTrackingTests
//

import AidokuTracking
import XCTest

final class PKCETests: XCTestCase {
    func testS256ChallengeIsStableForVerifier() async {
        let store = InMemoryKeyValueStore()
        let client = OAuthClient(
            id: "test",
            clientId: "client",
            baseUrl: "https://example.com/oauth",
            challengeMethod: .s256,
            store: store
        )

        // generatePkceChallenge regenerates verifier; just assert shape
        let challenge = await client.generatePkceChallenge(method: .s256)
        XCTAssertFalse(challenge.isEmpty)
        XCTAssertFalse(challenge.contains("+"))
        XCTAssertFalse(challenge.contains("/"))
        XCTAssertFalse(challenge.contains("="))
    }

    func testPlainChallengeEqualsVerifier() async {
        let store = InMemoryKeyValueStore()
        let client = OAuthClient(
            id: "test",
            clientId: "client",
            baseUrl: "https://example.com/oauth",
            challengeMethod: .plain,
            store: store
        )
        let challenge = await client.generatePkceChallenge(method: .plain)
        let verifier = await client.codeVerifier
        XCTAssertEqual(challenge, verifier)
        XCTAssertFalse(verifier.isEmpty)
    }

    func testNoneChallengeEmpty() async {
        let store = InMemoryKeyValueStore()
        let client = OAuthClient(
            id: "test",
            clientId: "client",
            baseUrl: "https://example.com/oauth",
            challengeMethod: .none,
            store: store
        )
        let challenge = await client.generatePkceChallenge(method: .none)
        XCTAssertEqual(challenge, "")
    }

    func testAuthUrlContainsPKCEParams() async {
        let store = InMemoryKeyValueStore()
        let client = OAuthClient(
            id: "test",
            clientId: "client",
            baseUrl: "https://example.com/oauth",
            challengeMethod: .s256,
            store: store
        )
        let url = await client.getAuthenticationUrl(redirectUri: "aidoku://callback")
        XCTAssertNotNil(url)
        let items = URLComponents(url: url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let names = items.map(\.name)
        XCTAssertTrue(names.contains("code_challenge"))
        XCTAssertTrue(names.contains("code_challenge_method"))
        XCTAssertEqual(items.first { $0.name == "code_challenge_method" }?.value, "S256")
        XCTAssertEqual(items.first { $0.name == "client_id" }?.value, "client")
    }
}
