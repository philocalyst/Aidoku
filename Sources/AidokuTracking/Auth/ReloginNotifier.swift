//
//  ReloginNotifier.swift
//  AidokuTracking
//

/// Notifies the host app that a tracker needs re-authentication (no UI dependency).
public protocol ReloginNotifier: Sendable {
    func notifyReloginNeeded(trackerName: String) async
}

public struct NoOpReloginNotifier: ReloginNotifier {
    public init() {}
    public func notifyReloginNeeded(trackerName: String) async {}
}
