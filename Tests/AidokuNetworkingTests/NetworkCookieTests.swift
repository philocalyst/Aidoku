//
//  NetworkCookieTests.swift
//  AidokuNetworkingTests
//

import AidokuNetworking
import Foundation
import XCTest

final class NetworkCookieTests: XCTestCase {
    func testMatchesHostAndPath() {
        let cookie = NetworkCookie(
            name: "a",
            value: "b",
            domain: "example.com",
            path: "/api"
        )
        XCTAssertTrue(cookie.matches(url: URL(string: "https://example.com/api/v1")!))
        XCTAssertTrue(cookie.matches(url: URL(string: "https://example.com/api")!))
        XCTAssertFalse(cookie.matches(url: URL(string: "https://example.com/apiv2")!))
        XCTAssertFalse(cookie.matches(url: URL(string: "https://other.com/api")!))
    }

    func testSecureCookieRequiresHTTPS() {
        let cookie = NetworkCookie(
            name: "s",
            value: "1",
            domain: "example.com",
            path: "/",
            isSecure: true
        )
        XCTAssertTrue(cookie.matches(url: URL(string: "https://example.com/")!))
        XCTAssertFalse(cookie.matches(url: URL(string: "http://example.com/")!))
    }

    func testExpiredCookieDoesNotMatch() {
        let cookie = NetworkCookie(
            name: "e",
            value: "1",
            domain: "example.com",
            path: "/",
            expiresDate: Date(timeIntervalSince1970: 0),
            isSessionOnly: false
        )
        XCTAssertTrue(cookie.isExpired())
        XCTAssertFalse(cookie.matches(url: URL(string: "https://example.com/")!))
    }

    func testRequestHeaderFormatting() {
        let cookies = [
            NetworkCookie(name: "a", value: "1", domain: "e.com"),
            NetworkCookie(name: "b", value: "2", domain: "e.com"),
        ]
        XCTAssertEqual(NetworkCookie.requestHeader(from: cookies), "a=1; b=2")
    }

    func testHTTPCookieRoundTrip() {
        let original = NetworkCookie(
            name: "sid",
            value: "xyz",
            domain: "example.com",
            path: "/",
            isSecure: true
        )
        guard let http = original.makeHTTPCookie() else {
            return XCTFail("failed to create HTTPCookie")
        }
        let restored = NetworkCookie(http)
        XCTAssertEqual(restored.name, "sid")
        XCTAssertEqual(restored.value, "xyz")
        XCTAssertEqual(restored.domain, "example.com")
        XCTAssertTrue(restored.isSecure)
    }

    func testHTTPMethodWasmValues() {
        XCTAssertEqual(HTTPMethod.get.wasmValue, 0)
        XCTAssertEqual(HTTPMethod.post.wasmValue, 1)
        XCTAssertEqual(HTTPMethod(wasmValue: 4), .delete)
    }
}
