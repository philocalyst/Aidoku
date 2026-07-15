//
//  CookieJarTests.swift
//  AidokuNetworkingTests
//

import AidokuNetworking
import Foundation
import XCTest

final class CookieJarTests: XCTestCase {
    func testSetAndRetrieveCookiesForURL() async {
        let jar = CookieJar()
        let url = URL(string: "https://example.com/path/page")!
        let cookie = NetworkCookie(
            name: "token",
            value: "xyz",
            domain: "example.com",
            path: "/"
        )
        await jar.setCookie(cookie)

        let cookies = await jar.cookies(for: url)
        XCTAssertEqual(cookies.count, 1)
        XCTAssertEqual(cookies.first?.value, "xyz")

        let header = await jar.cookieHeader(for: url)
        XCTAssertEqual(header, "token=xyz")
    }

    func testExpiredCookiesArePruned() async {
        let jar = CookieJar()
        let url = URL(string: "https://example.com/")!
        let expired = NetworkCookie(
            name: "old",
            value: "1",
            domain: "example.com",
            path: "/",
            expiresDate: Date(timeIntervalSince1970: 1),
            isSessionOnly: false
        )
        await jar.setCookie(expired)
        let cookies = await jar.cookies(for: url)
        XCTAssertTrue(cookies.isEmpty)
    }

    func testDeleteCookiesForURL() async {
        let jar = CookieJar()
        let url = URL(string: "https://cdn.example.com/a")!
        await jar.setCookie(
            NetworkCookie(name: "a", value: "1", domain: "cdn.example.com", path: "/")
        )
        await jar.deleteCookies(for: url)
        let cookies = await jar.cookies(for: url)
        XCTAssertTrue(cookies.isEmpty)
    }

    func testReplaceCookie() async {
        let jar = CookieJar()
        let url = URL(string: "https://site.test/")!
        await jar.setCookie(
            NetworkCookie(name: "cf_clearance", value: "old", domain: "site.test", path: "/")
        )
        await jar.replaceCookie(
            named: "cf_clearance",
            with: NetworkCookie(name: "cf_clearance", value: "new", domain: "site.test", path: "/"),
            for: url
        )
        let cookies = await jar.cookies(for: url)
        XCTAssertEqual(cookies.count, 1)
        XCTAssertEqual(cookies.first?.value, "new")
    }

    func testApplyingCookiesMergesExistingHeader() async {
        let jar = CookieJar()
        let url = URL(string: "https://example.com/")!
        await jar.setCookie(
            NetworkCookie(name: "jar", value: "1", domain: "example.com", path: "/")
        )
        let request = NetworkRequest.get(url, headers: ["Cookie": "local=2"])
        let decorated = await jar.applyingCookies(to: request)
        let header = decorated.value(forHeader: "Cookie") ?? ""
        XCTAssertTrue(header.contains("local=2"))
        XCTAssertTrue(header.contains("jar=1"))
    }

    func testStoreFromResponseHeaders() async {
        let jar = CookieJar()
        let url = URL(string: "https://example.com/login")!
        await jar.storeFromResponseHeaders(
            ["Set-Cookie": "sid=abc123; Path=/; Domain=example.com"],
            for: url
        )
        let cookies = await jar.cookies(for: url)
        XCTAssertTrue(cookies.contains { $0.name == "sid" && $0.value == "abc123" })
    }

    func testRemoveAll() async {
        let jar = CookieJar()
        await jar.setCookie(
            NetworkCookie(name: "x", value: "y", domain: "a.com", path: "/")
        )
        await jar.removeAll()
        let all = await jar.allCookies()
        XCTAssertTrue(all.isEmpty)
    }

    func testDomainMatchingSubdomain() async {
        let jar = CookieJar()
        await jar.setCookie(
            NetworkCookie(name: "d", value: "1", domain: ".example.com", path: "/")
        )
        let sub = URL(string: "https://www.example.com/")!
        let cookies = await jar.cookies(for: sub)
        XCTAssertEqual(cookies.count, 1)
    }
}
