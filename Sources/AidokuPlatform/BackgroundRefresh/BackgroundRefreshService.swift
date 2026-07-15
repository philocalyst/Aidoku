//
//  BackgroundRefreshService.swift
//  AidokuPlatform
//
//  Protocol for library / download background refresh.
//  Apple: optional BGTaskScheduler; elsewhere: Timer-based.
//

import Foundation

/// Handle identifying a registered background work item.
public struct BackgroundTaskIdentifier: RawRepresentable, Hashable, Sendable, Codable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public init(_ rawValue: String) {
        self.rawValue = rawValue
    }

    public static let libraryRefresh = BackgroundTaskIdentifier("xyz.skitty.Aidoku.libraryRefresh")
    public static let backup = BackgroundTaskIdentifier("xyz.skitty.Aidoku.backup")
    public static let downloads = BackgroundTaskIdentifier("xyz.skitty.Aidoku.downloads")
}

public struct BackgroundRefreshRequest: Sendable, Equatable {
    public var identifier: BackgroundTaskIdentifier
    public var earliestBeginDate: Date?
    public var requiresNetwork: Bool
    public var requiresExternalPower: Bool

    public init(
        identifier: BackgroundTaskIdentifier,
        earliestBeginDate: Date? = nil,
        requiresNetwork: Bool = true,
        requiresExternalPower: Bool = false
    ) {
        self.identifier = identifier
        self.earliestBeginDate = earliestBeginDate
        self.requiresNetwork = requiresNetwork
        self.requiresExternalPower = requiresExternalPower
    }
}

/// Schedules and runs deferred / periodic background work.
public protocol BackgroundRefreshService: Sendable {
    /// Register a handler. On Apple, call before app finishes launching for BGTask identifiers.
    func register(
        identifier: BackgroundTaskIdentifier,
        handler: @escaping @Sendable () async -> Void
    ) async

    /// Schedule a future run. Timer backends may interpret `earliestBeginDate` as fire date.
    func schedule(_ request: BackgroundRefreshRequest) async throws

    func cancel(identifier: BackgroundTaskIdentifier) async
    func cancelAll() async

    /// Immediately invoke the registered handler (useful for foreground refresh / tests).
    func runNow(identifier: BackgroundTaskIdentifier) async
}
