//
//  RateLimiter.swift
//  AidokuNetworking
//

import Foundation

/// Token-bucket / fixed-window rate limiter that *suspends* instead of blocking.
///
/// Legacy `WasmNet` returned HTTP 429 when limited and used a semaphore around
/// network I/O. This type instead cooperatively waits with `Task.sleep`, keeping
/// the cooperative thread pool free.
public actor RateLimiter {
    /// Unlimited limiter (no-op `acquire`).
    public static let unlimited = RateLimiter(maxRequests: 0, period: 60)

    /// Maximum requests allowed in each `period`. `0` or negative disables limiting.
    private var maxRequests: Int
    /// Window length in seconds.
    private var period: TimeInterval
    private var windowStart: Date?
    private var passedRequests: Int = 0

    public init(maxRequests: Int = 0, period: TimeInterval = 60) {
        self.maxRequests = maxRequests
        self.period = max(period, 0.001)
    }

    /// Current configuration snapshot.
    public var configuration: (maxRequests: Int, period: TimeInterval) {
        (maxRequests, period)
    }

    /// Whether limiting is currently active.
    public var isEnabled: Bool {
        maxRequests > 0
    }

    /// Update the rate limit. `maxRequests <= 0` disables limiting.
    public func configure(maxRequests: Int, period: TimeInterval) {
        self.maxRequests = maxRequests
        self.period = max(period, 0.001)
        // Reset window so the new budget applies immediately.
        self.windowStart = nil
        self.passedRequests = 0
    }

    /// Disable rate limiting.
    public func disable() {
        configure(maxRequests: 0, period: period)
    }

    /// Suspend until a request is permitted, then consume one slot.
    public func acquire() async {
        guard maxRequests > 0 else { return }

        while !Task.isCancelled {
            let now = Date()

            if let windowStart, now.timeIntervalSince(windowStart) < period {
                if passedRequests < maxRequests {
                    passedRequests += 1
                    return
                }
                // Wait until the current window ends.
                let elapsed = now.timeIntervalSince(windowStart)
                let remaining = max(period - elapsed, 0.001)
                try? await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000))
            } else {
                // New window.
                windowStart = now
                passedRequests = 1
                return
            }
        }
    }

    /// Non-suspending check: returns `true` and consumes a slot when allowed.
    public func tryAcquire() -> Bool {
        guard maxRequests > 0 else { return true }

        let now = Date()
        if let windowStart, now.timeIntervalSince(windowStart) < period {
            if passedRequests < maxRequests {
                passedRequests += 1
                return true
            }
            return false
        } else {
            windowStart = now
            passedRequests = 1
            return true
        }
    }

    /// Reset counters (does not change configuration).
    public func reset() {
        windowStart = nil
        passedRequests = 0
    }
}
