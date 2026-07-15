//
//  NullBackgroundRefresh.swift
//  AidokuPlatform
//

import Foundation

/// Records schedule/cancel calls without executing work (unless `runNow` is called).
public actor NullBackgroundRefreshService: BackgroundRefreshService {
    public private(set) var registered: Set<String> = []
    public private(set) var scheduled: [BackgroundRefreshRequest] = []
    private var handlers: [String: @Sendable () async -> Void] = [:]

    public init() {}

    public func register(
        identifier: BackgroundTaskIdentifier,
        handler: @escaping @Sendable () async -> Void
    ) async {
        registered.insert(identifier.rawValue)
        handlers[identifier.rawValue] = handler
    }

    public func schedule(_ request: BackgroundRefreshRequest) async throws {
        scheduled.removeAll { $0.identifier == request.identifier }
        scheduled.append(request)
    }

    public func cancel(identifier: BackgroundTaskIdentifier) async {
        scheduled.removeAll { $0.identifier == identifier }
    }

    public func cancelAll() async {
        scheduled.removeAll()
    }

    public func runNow(identifier: BackgroundTaskIdentifier) async {
        if let handler = handlers[identifier.rawValue] {
            await handler()
        }
    }
}
