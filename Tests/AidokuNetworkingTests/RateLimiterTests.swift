//
//  RateLimiterTests.swift
//  AidokuNetworkingTests
//

import AidokuNetworking
import XCTest

final class RateLimiterTests: XCTestCase {
    func testUnlimitedAlwaysAllows() async {
        let limiter = RateLimiter.unlimited
        XCTAssertTrue(await limiter.tryAcquire())
        XCTAssertTrue(await limiter.tryAcquire())
        await limiter.acquire() // must not hang
    }

    func testFixedWindowBudget() async {
        let limiter = RateLimiter(maxRequests: 2, period: 30)
        XCTAssertTrue(await limiter.tryAcquire())
        XCTAssertTrue(await limiter.tryAcquire())
        XCTAssertFalse(await limiter.tryAcquire())
    }

    func testResetRestoresBudget() async {
        let limiter = RateLimiter(maxRequests: 1, period: 60)
        XCTAssertTrue(await limiter.tryAcquire())
        XCTAssertFalse(await limiter.tryAcquire())
        await limiter.reset()
        XCTAssertTrue(await limiter.tryAcquire())
    }

    func testConfigureDisablesWhenZero() async {
        let limiter = RateLimiter(maxRequests: 1, period: 60)
        _ = await limiter.tryAcquire()
        await limiter.configure(maxRequests: 0, period: 60)
        XCTAssertTrue(await limiter.tryAcquire())
        XCTAssertFalse(await limiter.isEnabled)
    }

    func testAcquireWaitsForWindow() async {
        let limiter = RateLimiter(maxRequests: 1, period: 0.05)
        await limiter.acquire()

        let started = Date()
        await limiter.acquire()
        let elapsed = Date().timeIntervalSince(started)
        XCTAssertGreaterThanOrEqual(elapsed, 0.04)
    }
}
