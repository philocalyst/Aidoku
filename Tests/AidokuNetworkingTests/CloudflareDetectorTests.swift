//
//  CloudflareDetectorTests.swift
//  AidokuNetworkingTests
//

import AidokuNetworking
import Foundation
import XCTest

final class CloudflareDetectorTests: XCTestCase {
    private let detector = CloudflareDetector()

    func testDetectsChallengeErrorTitle() {
        let html = """
        <!DOCTYPE html><html><body>
        <h1 id="challenge-error-title">Sorry, you have been blocked</h1>
        </body></html>
        """
        let response = NetworkResponse(
            data: Data(html.utf8),
            statusCode: 403,
            headers: ["Server": "cloudflare"],
            url: URL(string: "https://example.com")
        )
        XCTAssertTrue(detector.isChallenge(response))
    }

    func testDetectsChallengeErrorText() {
        let html = #"<html><div id="challenge-error-text">Enable JS</div></html>"#
        XCTAssertTrue(
            detector.isChallenge(
                statusCode: 503,
                headers: ["server": "cloudflare-nginx"],
                body: Data(html.utf8)
            )
        )
    }

    func testIgnoresNonCloudflareServer() {
        let html = #"<html><div id="challenge-error-title">x</div></html>"#
        XCTAssertFalse(
            detector.isChallenge(
                statusCode: 403,
                headers: ["Server": "nginx"],
                body: Data(html.utf8)
            )
        )
    }

    func testIgnoresNonBlockedStatus() {
        let html = #"<html><div id="challenge-error-title">x</div></html>"#
        XCTAssertFalse(
            detector.isChallenge(
                statusCode: 200,
                headers: ["Server": "cloudflare"],
                body: Data(html.utf8)
            )
        )
    }

    func testIgnoresCloudflareWithoutChallengeMarkup() {
        let html = #"<html><body>Normal error</body></html>"#
        XCTAssertFalse(
            detector.isChallenge(
                statusCode: 403,
                headers: ["Server": "cloudflare"],
                body: Data(html.utf8)
            )
        )
    }

    func testDetectsTurnstileInput() {
        let html = """
        <html><form>
        <input type="hidden" name="cf-turnstile-response" value="">
        </form></html>
        """
        XCTAssertTrue(
            detector.isChallenge(
                statusCode: 403,
                headers: ["Server": "cloudflare"],
                body: Data(html.utf8)
            )
        )
    }

    func testFoundationHTTPURLResponseBridge() {
        let url = URL(string: "https://example.com")!
        let http = HTTPURLResponse(
            url: url,
            statusCode: 403,
            httpVersion: "HTTP/1.1",
            headerFields: ["Server": "cloudflare"]
        )!
        let data = Data(#"<html><div id="challenge-error-title">blocked</div></html>"#.utf8)
        XCTAssertTrue(detector.isChallenge(response: http, data: data))
    }
}
