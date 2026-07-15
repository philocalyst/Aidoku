//
//  NetworkClient.swift
//  AidokuNetworking
//

import Foundation

/// Sole HTTP entry point for Aidoku networking.
///
/// Responsibilities:
/// - Apply user-agent and cookies
/// - Rate-limit cooperatively
/// - Retry with exponential backoff / `Retry-After`
/// - Detect Cloudflare challenges and delegate to a `ChallengeSolver`
/// - Download response bodies to files
///
/// All mutable shared state lives in actors. No semaphores, no `BlockingTask`,
/// no WebKit.
public actor NetworkClient {
    /// Process-wide client sharing `CookieJar.shared` and `UserAgentService.shared`.
    public static let shared = NetworkClient(
        cookieJar: .shared,
        userAgentService: .shared
    )

    private let session: URLSession
    private let cookieJar: CookieJar
    private let userAgentService: UserAgentService
    private let rateLimiter: RateLimiter
    private var challengeSolver: any ChallengeSolver
    private var retryPolicy: RetryPolicy
    private let cloudflareDetector: CloudflareDetector
    /// Maximum challenge solve attempts per logical request.
    private let maxChallengeAttempts: Int

    // MARK: - Init

    /// - Parameters:
    ///   - session: Optional pre-built session (tests inject a mock-protocol session).
    ///   - configuration: Used only when `session` is `nil`. Copied before mutation.
    ///   - cookieJar: Cookie store used for injection and `Set-Cookie` capture.
    ///   - userAgentService: Async UA provider.
    ///   - rateLimiter: Cooperative rate limiter.
    ///   - challengeSolver: Challenge handler (defaults to `NullChallengeSolver`).
    ///   - retryPolicy: Backoff policy for retryable failures.
    ///   - cloudflareDetector: HTML/status heuristics for CF pages.
    ///   - maxChallengeAttempts: How many times to invoke the solver per request.
    public init(
        session: URLSession? = nil,
        configuration: URLSessionConfiguration = .ephemeral,
        cookieJar: CookieJar = CookieJar(),
        userAgentService: UserAgentService = UserAgentService(),
        rateLimiter: RateLimiter = RateLimiter(),
        challengeSolver: any ChallengeSolver = NullChallengeSolver(),
        retryPolicy: RetryPolicy = .default,
        cloudflareDetector: CloudflareDetector = .shared,
        maxChallengeAttempts: Int = 1
    ) {
        if let session {
            self.session = session
        } else {
            // Never mutate shared URLSessionConfiguration.ephemeral / .default.
            let config = (configuration.copy() as? URLSessionConfiguration)
                ?? URLSessionConfiguration.ephemeral
            // Cookie storage is owned by CookieJar.
            config.httpCookieStorage = nil
            config.httpShouldSetCookies = false
            config.httpCookieAcceptPolicy = .never
            self.session = URLSession(configuration: config)
        }
        self.cookieJar = cookieJar
        self.userAgentService = userAgentService
        self.rateLimiter = rateLimiter
        self.challengeSolver = challengeSolver
        self.retryPolicy = retryPolicy
        self.cloudflareDetector = cloudflareDetector
        self.maxChallengeAttempts = max(0, maxChallengeAttempts)
    }

    // MARK: - Configuration

    public func setChallengeSolver(_ solver: any ChallengeSolver) {
        challengeSolver = solver
    }

    public func setRetryPolicy(_ policy: RetryPolicy) {
        retryPolicy = policy
    }

    /// Configure the rate limiter.
    public func setRateLimit(maxRequests: Int, period: TimeInterval) async {
        await rateLimiter.configure(maxRequests: maxRequests, period: period)
    }

    public var cookies: CookieJar { cookieJar }
    public var userAgent: UserAgentService { userAgentService }
    public var limiter: RateLimiter { rateLimiter }

    // MARK: - Public request API

    /// Perform an HTTP request and return the response (including non-2xx).
    public func data(for request: NetworkRequest) async throws -> NetworkResponse {
        try await perform(request)
    }

    /// Perform a request and throw `NetworkError.http` on non-2xx.
    public func dataRequiringSuccess(for request: NetworkRequest) async throws -> NetworkResponse {
        let response = try await perform(request)
        guard response.isSuccess else {
            throw NetworkError.http(statusCode: response.statusCode)
        }
        return response
    }

    /// Convenience GET.
    public func data(from url: URL, headers: [String: String] = [:]) async throws -> NetworkResponse {
        try await data(for: .get(url, headers: headers))
    }

    /// Decode a JSON response body as `T` (requires 2xx).
    ///
    /// Uses a fresh `JSONDecoder` so no non-`Sendable` decoder crosses the actor boundary.
    public func object<T: Decodable>(
        _ type: T.Type = T.self,
        for request: NetworkRequest
    ) async throws -> T {
        let response = try await dataRequiringSuccess(for: request)
        return try response.decode(type)
    }

    public func object<T: Decodable>(
        _ type: T.Type = T.self,
        from url: URL,
        headers: [String: String] = [:]
    ) async throws -> T {
        try await object(type, for: .get(url, headers: headers))
    }

    // MARK: - Download API

    /// Download the response body to `destinationURL`.
    @discardableResult
    public func download(
        _ request: NetworkRequest,
        to destinationURL: URL,
        options: DownloadOptions = .default
    ) async throws -> DownloadResult {
        let response: NetworkResponse
        if options.allowNonSuccessStatus {
            response = try await data(for: request)
        } else {
            response = try await dataRequiringSuccess(for: request)
        }

        do {
            try DownloadHelpers.write(data: response.data, to: destinationURL, options: options)
        } catch {
            throw NetworkError.downloadFailed(String(describing: error))
        }
        return DownloadResult(fileURL: destinationURL, response: response)
    }

    /// Download `url` to `destinationURL`.
    @discardableResult
    public func download(
        from url: URL,
        to destinationURL: URL,
        headers: [String: String] = [:],
        options: DownloadOptions = .default
    ) async throws -> DownloadResult {
        try await download(.get(url, headers: headers), to: destinationURL, options: options)
    }

    /// Download to a unique temporary file. Caller owns cleanup.
    public func downloadToTemporaryFile(
        _ request: NetworkRequest,
        preferredFilename: String? = nil,
        options: DownloadOptions = .default
    ) async throws -> DownloadResult {
        let response: NetworkResponse
        if options.allowNonSuccessStatus {
            response = try await data(for: request)
        } else {
            response = try await dataRequiringSuccess(for: request)
        }

        let filename = preferredFilename
            ?? DownloadHelpers.suggestedFilename(for: response)
        let fileURL = DownloadHelpers.makeTemporaryFileURL(preferredFilename: filename)

        do {
            try DownloadHelpers.write(data: response.data, to: fileURL, options: options)
        } catch {
            throw NetworkError.downloadFailed(String(describing: error))
        }
        return DownloadResult(fileURL: fileURL, response: response)
    }

    // MARK: - Core pipeline

    private func perform(_ original: NetworkRequest) async throws -> NetworkResponse {
        if original.respectsRateLimit {
            await rateLimiter.acquire()
        }

        var request = original
        request = await userAgentService.applyingUserAgent(to: request)
        request = await cookieJar.applyingCookies(to: request)

        let policy = original.allowsRetry ? retryPolicy : .none
        var challengeBudget = original.solveChallenges ? maxChallengeAttempts : 0

        var attempt = 0
        var lastTransport: Error?

        while attempt < policy.maxAttempts {
            try Task.checkCancellation()

            do {
                let outcome = try await execute(
                    request: request,
                    challengeBudget: challengeBudget
                )
                // Carry forward any cookie/header mutations from challenge solving.
                request = outcome.request
                challengeBudget = outcome.challengeBudget
                let response = outcome.response

                if response.isSuccess || !policy.isRetryable(statusCode: response.statusCode) {
                    return response
                }

                attempt += 1
                if attempt >= policy.maxAttempts {
                    return response
                }

                let delay = policy.sleepInterval(forAttempt: attempt - 1, response: response)
                if delay > 0 {
                    try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                }
            } catch is CancellationError {
                throw NetworkError.cancelled
            } catch let error as NetworkError {
                switch error {
                case .challengeFailed, .challengeRequired, .cancelled:
                    throw error
                default:
                    lastTransport = error
                    attempt += 1
                    if attempt >= policy.maxAttempts || !policy.retryTransportErrors {
                        throw error
                    }
                    let delay = policy.delay(forAttempt: attempt - 1)
                    if delay > 0 {
                        try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                    }
                }
            } catch {
                lastTransport = error
                attempt += 1
                if attempt >= policy.maxAttempts || !policy.retryTransportErrors {
                    throw NetworkError.transport(String(describing: error))
                }
                let delay = policy.delay(forAttempt: attempt - 1)
                if delay > 0 {
                    try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                }
            }
        }

        throw lastTransport ?? NetworkError.maxRetriesExceeded(statusCode: nil)
    }

    private struct ExecuteOutcome: Sendable {
        var request: NetworkRequest
        var response: NetworkResponse
        var challengeBudget: Int
    }

    /// Single transport attempt + optional challenge solve/re-send.
    private func execute(
        request: NetworkRequest,
        challengeBudget: Int
    ) async throws -> ExecuteOutcome {
        var request = request
        var challengeBudget = challengeBudget

        let response = try await transport(request)

        if request.applyCookies {
            await cookieJar.storeFromResponse(response)
        }

        guard challengeBudget > 0, cloudflareDetector.isChallenge(response) else {
            return ExecuteOutcome(
                request: request,
                response: response,
                challengeBudget: challengeBudget
            )
        }

        challengeBudget -= 1
        let challenge = NetworkChallenge(
            kind: .cloudflare,
            request: request,
            response: response
        )

        let solution: ChallengeSolution
        do {
            solution = try await challengeSolver.solve(challenge)
        } catch let error as NetworkError {
            throw error
        } catch {
            throw NetworkError.challengeFailed(
                kind: ChallengeKind.cloudflare.rawValue,
                reason: String(describing: error)
            )
        }

        await apply(solution: solution, to: &request, responseURL: response.url ?? request.url)

        // Immediate follow-up after solving (does not consume an extra retry-policy attempt).
        let retryResponse = try await transport(request)
        if request.applyCookies {
            await cookieJar.storeFromResponse(retryResponse)
        }

        return ExecuteOutcome(
            request: request,
            response: retryResponse,
            challengeBudget: challengeBudget
        )
    }

    private func transport(_ request: NetworkRequest) async throws -> NetworkResponse {
        let urlRequest = request.toURLRequest()
        do {
            let (data, urlResponse) = try await session.data(for: urlRequest)
            return NetworkResponse(data: data, urlResponse: urlResponse)
        } catch is CancellationError {
            throw NetworkError.cancelled
        } catch {
            throw NetworkError.transport(String(describing: error))
        }
    }

    private func apply(
        solution: ChallengeSolution,
        to request: inout NetworkRequest,
        responseURL: URL
    ) async {
        if !solution.cookies.isEmpty {
            for cookie in solution.cookies {
                await cookieJar.replaceCookie(named: cookie.name, with: cookie, for: responseURL)
            }
            await cookieJar.setCookies(solution.cookies, for: responseURL)
        }
        for (key, value) in solution.headers {
            request.headers[key] = value
        }
        // Drop prior Cookie header so jar state is authoritative after solve.
        request.headers = request.headers.filter { $0.key.lowercased() != "cookie" }
        request = await cookieJar.applyingCookies(to: request)
    }
}
