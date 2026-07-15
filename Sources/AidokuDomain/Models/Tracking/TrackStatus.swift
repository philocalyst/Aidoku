//
//  TrackStatus.swift
//  AidokuDomain
//

/// Reading status on a tracking service.
public struct TrackStatus: Hashable, Codable, Sendable, RawRepresentable {
    public var rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public init(_ rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let reading = TrackStatus(1)
    public static let planning = TrackStatus(2)
    public static let completed = TrackStatus(3)
    public static let paused = TrackStatus(4)
    public static let dropped = TrackStatus(5)
    public static let rereading = TrackStatus(6)
    public static let none = TrackStatus(7)

    /// Built-in statuses typically offered by trackers.
    public static let defaultStatuses: [TrackStatus] = [
        .reading, .planning, .completed, .rereading, .paused, .dropped,
    ]

    public var stringValue: String {
        switch rawValue {
        case 1: "reading"
        case 2: "planning"
        case 3: "completed"
        case 4: "paused"
        case 5: "dropped"
        case 6: "rereading"
        default: "unknown"
        }
    }
}
