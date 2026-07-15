//
//  RetryPolicyTests.swift
//  AidokuNetworkingTests
//

import AidokuNetworking
import XCTest

final class RetryPolicyTests: XCTestCase {
    func testExponentialBackoffClamped() {
        let policy = RetryPolicy(maxAttempts: 5, baseDelay: 1, maxDelay: 5, multiplier: 2)
        XCTAssertEqual(policy.delay(forAttempt: 0), 1)
        XCTAssertEqual(policy.delay(forAttempt: 1), 2)
        XCTAssertEqual(policy.delay(forAttempt: 2), 4)
        XCTAssertEqual(policy.delay(forAttempt: 3), 5) // clamped
    }

    func testParseRetryAfterSeconds() {
        let delay = RetryPolicy.parseRetryAfter("3", maxDelay: 60)
        XCTAssertEqual(delay, 3)
    }

    func testParseRetryAfterClamped() {
        let delay = RetryPolicy.parseRetryAfter("999", maxDelay: 10)
        XCTAssertEqual(delay, 10)
    }

    func testParseRetryAfterHTTPDate() {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"

        let future = Date().addingTimeInterval(4)
        let header = formatter.string(from: future)
        let delay = RetryPolicy.parseRetryAfter(header, maxDelay: 60, now: Date())
        XCTAssertNotNil(delay)
        XCTAssertGreaterThan(delay!, 0)
        XCTAssertLessThanOrEqual(delay!, 5)
    }

    func testSleepIntervalPrefersRetryAfter() {
        let policy = RetryPolicy(baseDelay: 10, maxDelay: 60, honorRetryAfter: true)
        let response = NetworkResponse(
            data: Data(),
            statusCode: 429,
            headers: ["Retry-After": "1"]
        )
        XCTAssertEqual(policy.sleepInterval(forAttempt: 0, response: response), 1)
    }

    func testWithBackoffEventuallySucceeds() async throws {
        actor Box {
            var n = 0
            func tick() -> Int {
                n += 1
                return n
            }
        }
        let box = Box()
        let policy = RetryPolicy(maxAttempts: 3, baseDelay: 0.01, maxDelay: 0.02)

        let value: Int = try await Retry.withBackoff(policy: policy) { _ in
            let n = await box.tick()
            if n < 3 { throw NetworkError.transport("fail \(n)") }
            return n
        }
        XCTAssertEqual(value, 3)
    }

    func testWithBackoffExhausts() async {
        let policy = RetryPolicy(maxAttempts: 2, baseDelay: 0.01, maxDelay: 0.02)
        do {
            let _: Int = try await Retry.withBackoff(policy: policy) { _ in
                throw NetworkError.transport("always")
            }
            XCTFail("expected throw")
        } catch let error as NetworkError {
            XCTAssertEqual(error, .transport("always"))
        } catch {
            XCTFail("unexpected \(error)")
        }
    }

    func testRequestRetryOnStatusCode() async throws {
        actor Box {
            var n = 0
            func tick() -> Int {
                n += 1
                return n
            }
        }
        let box = Box()
        let policy = RetryPolicy(maxAttempts: 3, baseDelay: 0.01, maxDelay: 0.02)

        let response = try await Retry.request(policy: policy) { _ in
            let n = await box.tick()
            if n < 2 {
                return NetworkResponse(data: Data(), statusCode: 503)
            }
            return NetworkResponse(data: Data("ok".utf8), statusCode: 200)
        }
        XCTAssertEqual(response.statusCode, 200)
    }

    func testNonePolicySingleAttempt() {
        XCTAssertEqual(RetryPolicy.none.maxAttempts, 1)
    }
}
