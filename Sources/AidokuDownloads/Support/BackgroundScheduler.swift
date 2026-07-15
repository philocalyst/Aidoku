//
//  BackgroundScheduler.swift
//  AidokuDownloads
//
//  Protocol stub replacing BGTaskScheduler for cross-platform builds.
//

import Foundation

/// Schedules deferred work without binding to `BGTaskScheduler` / UIKit.
public protocol BackgroundScheduler: Sendable {
    /// Request that work identified by `id` run no earlier than `earliestBeginDate`.
    func schedule(id: String, earliestBeginDate: Date?) async throws

    /// Cancel a previously scheduled request.
    func cancel(id: String) async

    /// Cancel all scheduled requests owned by this scheduler.
    func cancelAll() async
}

/// No-op scheduler used on platforms without background task APIs (and in tests).
public struct NoOpBackgroundScheduler: BackgroundScheduler {
    public init() {}

    public func schedule(id: String, earliestBeginDate: Date?) async throws {}
    public func cancel(id: String) async {}
    public func cancelAll() async {}
}

/// In-memory scheduler that records schedule/cancel calls for tests.
public actor RecordingBackgroundScheduler: BackgroundScheduler {
    public private(set) var scheduled: [(id: String, earliest: Date?)] = []
    public private(set) var cancelled: [String] = []

    public init() {}

    public func schedule(id: String, earliestBeginDate: Date?) async throws {
        scheduled.append((id, earliestBeginDate))
    }

    public func cancel(id: String) async {
        cancelled.append(id)
        scheduled.removeAll { $0.id == id }
    }

    public func cancelAll() async {
        cancelled.append(contentsOf: scheduled.map(\.id))
        scheduled.removeAll()
    }
}
