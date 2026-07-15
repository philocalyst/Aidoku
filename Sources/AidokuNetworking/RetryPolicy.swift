//
//  RetryPolicy.swift
//  AidokuNetworking
//

import Foundation

/// Configuration for exponential backoff retries.
public struct RetryPolicy: Sendable, Hashable, Equatable {
    /// Total attempts including the initial try. Minimum effective value is 1.
    public var maxAttempts: Int
    /// Base delay in seconds before the first retry.
    public var baseDelay: TimeInterval
    /// Upper bound for computed delay (and `Retry-After` clamp).
    public var maxDelay: TimeInterval
    /// Exponential multiplier applied per attempt (`base * multiplier^attempt`).
    public var multiplier: Double
    /// HTTP status codes that should trigger a retry.
    public var retryableStatusCodes: Set<Int>
    /// Whether transport-level failures are retried.
    public var retryTransportErrors: Bool
    /// Honor `Retry-After` response headers when present.
    public var honorRetryAfter: Bool

    public init(
        maxAttempts: Int = 3,
        baseDelay: TimeInterval = 1,
        maxDelay: TimeInterval = 60,
        multiplier: Double = 2,
        retryableStatusCodes: Set<Int> = RetryPolicy.defaultRetryableStatusCodes,
        retryTransportErrors: Bool = true,
        honorRetryAfter: Bool = true
    ) {
        self.maxAttempts = max(1, maxAttempts)
        self.baseDelay = max(0, baseDelay)
        self.maxDelay = max(0, maxDelay)
        self.multiplier = max(1, multiplier)
        self.retryableStatusCodes = retryableStatusCodes
        self.retryTransportErrors = retryTransportErrors
        self.honorRetryAfter = honorRetryAfter
    }

    public static let defaultRetryableStatusCodes: Set<Int> = [
        408, 429, 500, 502, 503, 504,
    ]

    public static let `default` = RetryPolicy()

    /// No retries beyond the first attempt.
    public static let none = RetryPolicy(maxAttempts: 1)

    /// Aggressive policy suited to image/page downloads.
    public static let downloads = RetryPolicy(
        maxAttempts: 5,
        baseDelay: 1,
        maxDelay: 30,
        multiplier: 2,
        retryableStatusCodes: [429, 500, 502, 503, 504]
    )

    /// Delay for zero-based retry attempt index (`0` = first retry after failure).
    public func delay(forAttempt attempt: Int) -> TimeInterval {
        let raw = baseDelay * pow(multiplier, Double(max(0, attempt)))
        return min(maxDelay, raw)
    }

    public func isRetryable(statusCode: Int) -> Bool {
        retryableStatusCodes.contains(statusCode)
    }

    // MARK: - Retry-After

    /// Parse a `Retry-After` header (delta-seconds or HTTP-date).
    public static func parseRetryAfter(
        _ value: String?,
        maxDelay: TimeInterval = 60,
        now: Date = Date()
    ) -> TimeInterval? {
        guard
            let value = value?.trimmingCharacters(in: .whitespacesAndNewlines),
            !value.isEmpty
        else {
            return nil
        }

        // Retry-After: <delay-seconds>
        if let seconds = TimeInterval(value) {
            return min(maxDelay, max(0, seconds))
        }

        // Retry-After: <http-date>
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        if let date = formatter.date(from: value) {
            return min(maxDelay, max(0, date.timeIntervalSince(now)))
        }
        return nil
    }

    /// Resolve sleep interval for a failed attempt, preferring `Retry-After`.
    public func sleepInterval(
        forAttempt attempt: Int,
        response: NetworkResponse?
    ) -> TimeInterval {
        if honorRetryAfter,
           let header = response?.value(forHeader: "Retry-After"),
           let retryAfter = Self.parseRetryAfter(header, maxDelay: maxDelay)
        {
            return retryAfter
        }
        return delay(forAttempt: attempt)
    }
}

// MARK: - Executor

/// Cooperative retry helper (no semaphores / blocking waits).
public enum Retry {
    /// Run `operation` with exponential backoff according to `policy`.
    ///
    /// - Parameters:
    ///   - policy: Retry configuration.
    ///   - operation: Zero-based attempt work. Throw `NetworkError.cancelled` / `CancellationError` to abort.
    ///   - shouldRetry: Decide whether a thrown error is retryable for the given attempt.
    ///   - onRetry: Optional callback before sleeping (attempt that just failed, delay).
    public static func withBackoff<T: Sendable>(
        policy: RetryPolicy,
        operation: @Sendable (_ attempt: Int) async throws -> T,
        shouldRetry: @Sendable (_ error: Error, _ attempt: Int) -> Bool = { _, _ in true },
        onRetry: (@Sendable (_ attempt: Int, _ delay: TimeInterval, _ error: Error) async -> Void)? = nil
    ) async throws -> T {
        var lastError: Error?
        let attempts = policy.maxAttempts

        for attempt in 0..<attempts {
            try Task.checkCancellation()
            do {
                return try await operation(attempt)
            } catch is CancellationError {
                throw NetworkError.cancelled
            } catch {
                lastError = error
                let isLast = attempt >= attempts - 1
                if isLast || !shouldRetry(error, attempt) {
                    throw error
                }
                let delay = policy.delay(forAttempt: attempt)
                if let onRetry {
                    await onRetry(attempt, delay, error)
                }
                if delay > 0 {
                    try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                }
            }
        }

        throw lastError ?? NetworkError.maxRetriesExceeded(statusCode: nil)
    }

    /// Retry an HTTP-producing operation based on status codes and transport errors.
    public static func request(
        policy: RetryPolicy,
        operation: @Sendable (_ attempt: Int) async throws -> NetworkResponse,
        onRetry: (@Sendable (_ attempt: Int, _ delay: TimeInterval, _ response: NetworkResponse?) async -> Void)? = nil
    ) async throws -> NetworkResponse {
        var lastResponse: NetworkResponse?
        var lastTransport: Error?
        let attempts = policy.maxAttempts

        for attempt in 0..<attempts {
            try Task.checkCancellation()
            do {
                let response = try await operation(attempt)
                lastResponse = response
                if response.isSuccess || !policy.isRetryable(statusCode: response.statusCode) {
                    return response
                }
                let isLast = attempt >= attempts - 1
                if isLast {
                    return response
                }
                let delay = policy.sleepInterval(forAttempt: attempt, response: response)
                if let onRetry {
                    await onRetry(attempt, delay, response)
                }
                if delay > 0 {
                    try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                }
            } catch is CancellationError {
                throw NetworkError.cancelled
            } catch {
                lastTransport = error
                let isLast = attempt >= attempts - 1
                if isLast || !policy.retryTransportErrors {
                    throw error
                }
                let delay = policy.delay(forAttempt: attempt)
                if let onRetry {
                    await onRetry(attempt, delay, nil)
                }
                if delay > 0 {
                    try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                }
            }
        }

        if let lastResponse { return lastResponse }
        throw lastTransport ?? NetworkError.maxRetriesExceeded(statusCode: nil)
    }
}
