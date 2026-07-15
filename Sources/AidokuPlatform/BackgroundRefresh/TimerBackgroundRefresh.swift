//
//  TimerBackgroundRefresh.swift
//  AidokuPlatform
//
//  Timer / Task.sleep based refresh for non-BGTask platforms (and as Apple fallback).
//

import Foundation

/// Cooperative task-based scheduler using `Task.sleep` until `earliestBeginDate`.
public actor TimerBackgroundRefreshService: BackgroundRefreshService {
    private var handlers: [String: @Sendable () async -> Void] = [:]
    private var tasks: [String: Task<Void, Never>] = [:]
    /// Optional interval used when `earliestBeginDate` is nil (default 1 hour).
    public var defaultInterval: TimeInterval

    public init(defaultInterval: TimeInterval = 60 * 60) {
        self.defaultInterval = defaultInterval
    }

    public func register(
        identifier: BackgroundTaskIdentifier,
        handler: @escaping @Sendable () async -> Void
    ) async {
        handlers[identifier.rawValue] = handler
    }

    public func schedule(_ request: BackgroundRefreshRequest) async throws {
        let id = request.identifier.rawValue
        tasks[id]?.cancel()

        let fireDate = request.earliestBeginDate ?? Date().addingTimeInterval(defaultInterval)
        let delay = max(0, fireDate.timeIntervalSinceNow)

        let handler = handlers[id]
        tasks[id] = Task { [weak self] in
            let ns = UInt64(delay * 1_000_000_000)
            try? await Task.sleep(nanoseconds: ns)
            guard !Task.isCancelled else { return }
            if let handler {
                await handler()
            }
            // Optionally reschedule periodically when no explicit date was given.
            if request.earliestBeginDate == nil, let self {
                let next = BackgroundRefreshRequest(
                    identifier: request.identifier,
                    earliestBeginDate: nil,
                    requiresNetwork: request.requiresNetwork,
                    requiresExternalPower: request.requiresExternalPower
                )
                try? await self.schedule(next)
            }
        }
    }

    public func cancel(identifier: BackgroundTaskIdentifier) async {
        tasks[identifier.rawValue]?.cancel()
        tasks[identifier.rawValue] = nil
    }

    public func cancelAll() async {
        for task in tasks.values {
            task.cancel()
        }
        tasks.removeAll()
    }

    public func runNow(identifier: BackgroundTaskIdentifier) async {
        if let handler = handlers[identifier.rawValue] {
            await handler()
        }
    }
}
