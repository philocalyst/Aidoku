//
//  NetworkClientTests.swift
//  AidokuNetworkingTests
//

import AidokuNetworking
import Foundation
import XCTest

final class NetworkClientTests: XCTestCase {
    override func tearDown() {
        super.tearDown()
        MockURLProtocol.reset()
    }

    private func makeClient(
        challengeSolver: any ChallengeSolver = NullChallengeSolver(),
        retryPolicy: RetryPolicy = .none,
        cookieJar: CookieJar = CookieJar(),
        userAgent: UserAgentService = UserAgentService(defaultUserAgent: "TestUA/1.0"),
        rateLimiter: RateLimiter = RateLimiter()
    ) -> NetworkClient {
        NetworkClient(
            session: MockURLProtocol.makeSession(),
            cookieJar: cookieJar,
            userAgentService: userAgent,
            rateLimiter: rateLimiter,
            challengeSolver: challengeSolver,
            retryPolicy: retryPolicy
        )
    }

    func testSuccessfulGETReturnsBodyAndStatus() async throws {
        let url = URL(string: "https://example.com/api")!
        MockURLProtocol.requestHandler = { request in
            XCTAssertEqual(request.url, url)
            XCTAssertEqual(request.httpMethod, "GET")
            let response = MockURLProtocol.makeHTTPURLResponse(url: url, statusCode: 200)
            return (response, Data("hello".utf8))
        }

        let client = makeClient()
        let response = try await client.data(for: .get(url))

        XCTAssertEqual(response.statusCode, 200)
        XCTAssertEqual(response.text, "hello")
        XCTAssertTrue(response.isSuccess)
    }

    func testInjectsDefaultUserAgentWhenMissing() async throws {
        let url = URL(string: "https://example.com/ua")!
        MockURLProtocol.requestHandler = { request in
            XCTAssertEqual(request.value(forHTTPHeaderField: "User-Agent"), "TestUA/1.0")
            let response = MockURLProtocol.makeHTTPURLResponse(url: url)
            return (response, Data())
        }

        let client = makeClient()
        _ = try await client.data(for: .get(url))
    }

    func testPreservesExplicitUserAgent() async throws {
        let url = URL(string: "https://example.com/ua2")!
        MockURLProtocol.requestHandler = { request in
            XCTAssertEqual(request.value(forHTTPHeaderField: "User-Agent"), "Custom/9")
            let response = MockURLProtocol.makeHTTPURLResponse(url: url)
            return (response, Data())
        }

        let client = makeClient()
        _ = try await client.data(for: .get(url, headers: ["User-Agent": "Custom/9"]))
    }

    func testStoresAndSendsCookies() async throws {
        let url = URL(string: "https://example.com/cookie")!
        let jar = CookieJar()
        var seenCookieHeader: String?

        MockURLProtocol.requestHandler = { request in
            seenCookieHeader = request.value(forHTTPHeaderField: "Cookie")
            let response = MockURLProtocol.makeHTTPURLResponse(
                url: url,
                statusCode: 200,
                headers: ["Set-Cookie": "session=abc; Path=/; Domain=example.com"]
            )
            return (response, Data("ok".utf8))
        }

        let client = makeClient(cookieJar: jar)
        _ = try await client.data(for: .get(url))

        let cookies = await jar.cookies(for: url)
        XCTAssertTrue(cookies.contains { $0.name == "session" && $0.value == "abc" })

        // Second request should include the stored cookie.
        MockURLProtocol.requestHandler = { request in
            seenCookieHeader = request.value(forHTTPHeaderField: "Cookie")
            let response = MockURLProtocol.makeHTTPURLResponse(url: url)
            return (response, Data())
        }
        _ = try await client.data(for: .get(url))
        XCTAssertEqual(seenCookieHeader, "session=abc")
    }

    func testJSONDecoding() async throws {
        struct Payload: Decodable, Equatable {
            let id: Int
            let name: String
        }

        let url = URL(string: "https://example.com/json")!
        let body = Data(#"{"id":7,"name":"Aidoku"}"#.utf8)
        MockURLProtocol.requestHandler = { _ in
            let response = MockURLProtocol.makeHTTPURLResponse(
                url: url,
                headers: ["Content-Type": "application/json"]
            )
            return (response, body)
        }

        let client = makeClient()
        let payload: Payload = try await client.object(from: url)
        XCTAssertEqual(payload, Payload(id: 7, name: "Aidoku"))
    }

    func testDataRequiringSuccessThrowsOn404() async throws {
        let url = URL(string: "https://example.com/missing")!
        MockURLProtocol.requestHandler = { _ in
            let response = MockURLProtocol.makeHTTPURLResponse(url: url, statusCode: 404)
            return (response, Data("nope".utf8))
        }

        let client = makeClient()
        do {
            _ = try await client.dataRequiringSuccess(for: .get(url))
            XCTFail("expected throw")
        } catch let error as NetworkError {
            XCTAssertEqual(error, .http(statusCode: 404))
        }
    }

    func testRetryOn503ThenSuccess() async throws {
        let url = URL(string: "https://example.com/flaky")!
        let counter = RequestCounter()

        MockURLProtocol.requestHandler = { _ in
            let n = counter.increment()
            if n == 1 {
                let response = MockURLProtocol.makeHTTPURLResponse(url: url, statusCode: 503)
                return (response, Data("busy".utf8))
            }
            let response = MockURLProtocol.makeHTTPURLResponse(url: url, statusCode: 200)
            return (response, Data("ok".utf8))
        }

        let policy = RetryPolicy(
            maxAttempts: 3,
            baseDelay: 0.01,
            maxDelay: 0.05,
            multiplier: 2
        )
        let client = makeClient(retryPolicy: policy)
        let response = try await client.data(for: .get(url))
        XCTAssertEqual(response.statusCode, 200)
        XCTAssertEqual(response.text, "ok")
        XCTAssertEqual(counter.value, 2)
    }

    func testHonorsRetryAfterHeader() async throws {
        let url = URL(string: "https://example.com/retry-after")!
        let counter = RequestCounter()
        let started = Date()

        MockURLProtocol.requestHandler = { _ in
            let n = counter.increment()
            if n == 1 {
                let response = MockURLProtocol.makeHTTPURLResponse(
                    url: url,
                    statusCode: 429,
                    headers: ["Retry-After": "0"]
                )
                return (response, Data())
            }
            let response = MockURLProtocol.makeHTTPURLResponse(url: url, statusCode: 200)
            return (response, Data("done".utf8))
        }

        let policy = RetryPolicy(
            maxAttempts: 2,
            baseDelay: 10, // would be slow if Retry-After ignored
            maxDelay: 10,
            honorRetryAfter: true
        )
        let client = makeClient(retryPolicy: policy)
        let response = try await client.data(for: .get(url))
        XCTAssertEqual(response.statusCode, 200)
        XCTAssertLessThan(Date().timeIntervalSince(started), 2)
    }

    func testChallengeSolverInvokedAndRetrySucceeds() async throws {
        let url = URL(string: "https://manga.example/cf")!
        let jar = CookieJar()
        let counter = RequestCounter()

        let challengeHTML = """
        <html><body>
        <div id="challenge-error-title">Sorry</div>
        </body></html>
        """

        MockURLProtocol.requestHandler = { request in
            let n = counter.increment()
            if n == 1 {
                let response = MockURLProtocol.makeHTTPURLResponse(
                    url: url,
                    statusCode: 403,
                    headers: ["Server": "cloudflare"]
                )
                return (response, Data(challengeHTML.utf8))
            }
            // After solver, cookie should be present.
            let cookie = request.value(forHTTPHeaderField: "Cookie") ?? ""
            XCTAssertTrue(cookie.contains("cf_clearance=cleared"))
            let response = MockURLProtocol.makeHTTPURLResponse(url: url, statusCode: 200)
            return (response, Data("manga".utf8))
        }

        let solver = StubChallengeSolver { challenge in
            XCTAssertEqual(challenge.kind, .cloudflare)
            let cookie = NetworkCookie(
                name: "cf_clearance",
                value: "cleared",
                domain: "manga.example",
                path: "/",
                isSessionOnly: true
            )
            return ChallengeSolution(cookies: [cookie])
        }

        let client = makeClient(
            challengeSolver: solver,
            retryPolicy: .none,
            cookieJar: jar
        )
        let response = try await client.data(for: .get(url))
        XCTAssertEqual(response.statusCode, 200)
        XCTAssertEqual(response.text, "manga")

        let cookies = await jar.cookies(for: url)
        XCTAssertTrue(cookies.contains { $0.name == "cf_clearance" })
    }

    func testNullChallengeSolverThrowsOnCloudflare() async throws {
        let url = URL(string: "https://manga.example/blocked")!
        let challengeHTML = #"<html><div id="challenge-error-text">x</div></html>"#

        MockURLProtocol.requestHandler = { _ in
            let response = MockURLProtocol.makeHTTPURLResponse(
                url: url,
                statusCode: 503,
                headers: ["Server": "cloudflare-nginx"]
            )
            return (response, Data(challengeHTML.utf8))
        }

        let client = makeClient(challengeSolver: NullChallengeSolver())
        do {
            _ = try await client.data(for: .get(url))
            XCTFail("expected challenge failure")
        } catch let error as NetworkError {
            guard case .challengeFailed(let kind, _) = error else {
                return XCTFail("unexpected error \(error)")
            }
            XCTAssertEqual(kind, "cloudflare")
        }
    }

    func testDownloadWritesFile() async throws {
        let url = URL(string: "https://example.com/file.bin")!
        let payload = Data("file-bytes".utf8)
        MockURLProtocol.requestHandler = { _ in
            let response = MockURLProtocol.makeHTTPURLResponse(url: url)
            return (response, payload)
        }

        let destination = FileManager.default.temporaryDirectory
            .appendingPathComponent("AidokuNetworkingTests")
            .appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("out.bin")

        let client = makeClient()
        let result = try await client.download(from: url, to: destination)
        XCTAssertEqual(result.bytesWritten, payload.count)
        XCTAssertEqual(try Data(contentsOf: destination), payload)

        try? FileManager.default.removeItem(at: destination.deletingLastPathComponent())
    }

    func testDownloadToTemporaryFile() async throws {
        let url = URL(string: "https://example.com/tmp.png")!
        MockURLProtocol.requestHandler = { _ in
            let response = MockURLProtocol.makeHTTPURLResponse(
                url: url,
                headers: ["Content-Disposition": "attachment; filename=\"cover.png\""]
            )
            return (response, Data([0x89, 0x50, 0x4E, 0x47]))
        }

        let client = makeClient()
        let result = try await client.downloadToTemporaryFile(.get(url))
        XCTAssertTrue(FileManager.default.fileExists(atPath: result.fileURL.path))
        XCTAssertEqual(result.fileURL.lastPathComponent, "cover.png")
        try? FileManager.default.removeItem(at: result.fileURL)
    }

    func testRateLimiterSerializesBursts() async throws {
        let url = URL(string: "https://example.com/limited")!
        let counter = RequestCounter()
        MockURLProtocol.requestHandler = { _ in
            counter.increment()
            let response = MockURLProtocol.makeHTTPURLResponse(url: url)
            return (response, Data())
        }

        let limiter = RateLimiter(maxRequests: 2, period: 60)
        let client = makeClient(rateLimiter: limiter)

        // First two should pass immediately.
        _ = try await client.data(for: .get(url))
        _ = try await client.data(for: .get(url))
        XCTAssertEqual(counter.value, 2)

        // tryAcquire should now fail.
        let allowed = await limiter.tryAcquire()
        XCTAssertFalse(allowed)
    }

    func testPOSTSendsBody() async throws {
        let url = URL(string: "https://example.com/post")!
        let body = Data(#"{"a":1}"#.utf8)

        MockURLProtocol.requestHandler = { request in
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.httpBody, body)
            let response = MockURLProtocol.makeHTTPURLResponse(url: url, statusCode: 201)
            return (response, Data("created".utf8))
        }

        let client = makeClient()
        let response = try await client.data(for: .post(url, body: body))
        XCTAssertEqual(response.statusCode, 201)
    }
}

// MARK: - Helpers

/// Lock-backed counter safe to use from synchronous `URLProtocol` handlers.
private final class RequestCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var _value = 0

    var value: Int {
        lock.lock(); defer { lock.unlock() }
        return _value
    }

    @discardableResult
    func increment() -> Int {
        lock.lock(); defer { lock.unlock() }
        _value += 1
        return _value
    }
}

private struct StubChallengeSolver: ChallengeSolver {
    let handler: @Sendable (NetworkChallenge) async throws -> ChallengeSolution

    func solve(_ challenge: NetworkChallenge) async throws -> ChallengeSolution {
        try await handler(challenge)
    }
}
