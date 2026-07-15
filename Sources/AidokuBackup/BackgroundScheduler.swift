//
//  BackgroundScheduler.swift
//  AidokuBackup
//
//  Protocol stub replacing BGTaskScheduler for automatic backups.
//

import Foundation

/// Schedules deferred backup work without binding to `BGTaskScheduler`.
public protocol BackgroundScheduler: Sendable {
    func schedule(id: String, earliestBeginDate: Date?) async throws
    func cancel(id: String) async
    func cancelAll() async
}

public struct NoOpBackgroundScheduler: BackgroundScheduler {
    public init() {}

    public func schedule(id: String, earliestBeginDate: Date?) async throws {}
    public func cancel(id: String) async {}
    public func cancelAll() async {}
}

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
