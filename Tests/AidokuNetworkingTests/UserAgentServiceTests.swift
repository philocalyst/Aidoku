//
//  UserAgentServiceTests.swift
//  AidokuNetworkingTests
//

import AidokuNetworking
import XCTest

final class UserAgentServiceTests: XCTestCase {
    func testDefaultUserAgentWithoutProvider() async {
        let service = UserAgentService(defaultUserAgent: "Default/1")
        let ua = await service.getUserAgent()
        XCTAssertEqual(ua, "Default/1")
    }

    func testProviderOverridesDefault() async {
        let service = UserAgentService(defaultUserAgent: "Default/1")
        await service.setProvider {
            "ProviderUA/2"
        }
        let ua = await service.getUserAgent()
        XCTAssertEqual(ua, "ProviderUA/2")
        // Cached
        let again = await service.getUserAgent()
        XCTAssertEqual(again, "ProviderUA/2")
    }

    func testEmptyProviderFallsBackToDefault() async {
        let service = UserAgentService(defaultUserAgent: "Fallback/9")
        await service.setProvider { "" }
        let ua = await service.getUserAgent()
        XCTAssertEqual(ua, "Fallback/9")
    }

    func testSetCachedUserAgent() async {
        let service = UserAgentService(defaultUserAgent: "Default/1")
        await service.setCachedUserAgent("Cached/3")
        let ua = await service.getUserAgent()
        XCTAssertEqual(ua, "Cached/3")
    }

    func testClearCacheUsesProviderAgain() async {
        actor CallCount {
            var n = 0
            func tick() -> Int {
                n += 1
                return n
            }
        }
        let count = CallCount()
        let service = UserAgentService(defaultUserAgent: "Default/1")
        await service.setProvider {
            let n = await count.tick()
            return "UA-\(n)"
        }
        XCTAssertEqual(await service.getUserAgent(), "UA-1")
        await service.clearCache()
        XCTAssertEqual(await service.getUserAgent(), "UA-2")
    }

    func testApplyingUserAgentSkipsWhenPresent() async {
        let service = UserAgentService(defaultUserAgent: "Default/1")
        let url = URL(string: "https://example.com")!
        let request = NetworkRequest.get(url, headers: ["User-Agent": "Keep/1"])
        let decorated = await service.applyingUserAgent(to: request)
        XCTAssertEqual(decorated.value(forHeader: "User-Agent"), "Keep/1")
    }

    func testApplyingUserAgentFillsWhenMissing() async {
        let service = UserAgentService(defaultUserAgent: "Default/1")
        let url = URL(string: "https://example.com")!
        let decorated = await service.applyingUserAgent(to: .get(url))
        XCTAssertEqual(decorated.value(forHeader: "User-Agent"), "Default/1")
    }
}
