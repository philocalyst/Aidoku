//
//  TrackingLogger.swift
//  AidokuTracking
//

/// Minimal injectable logger so trackers don't depend on the app LogManager.
public protocol TrackingLogger: Sendable {
    func error(_ message: String) async
    func warn(_ message: String) async
    func info(_ message: String) async
}

public struct PrintTrackingLogger: TrackingLogger {
    public init() {}
    public func error(_ message: String) async { print("[AidokuTracking:error] \(message)") }
    public func warn(_ message: String) async { print("[AidokuTracking:warn] \(message)") }
    public func info(_ message: String) async { print("[AidokuTracking:info] \(message)") }
}

public struct NoOpTrackingLogger: TrackingLogger {
    public init() {}
    public func error(_ message: String) async {}
    public func warn(_ message: String) async {}
    public func info(_ message: String) async {}
}
