//
//  TrackStatus.swift
//  AidokuTracking
//

import Foundation

/// Integer-backed reading status on a tracker.
public struct TrackStatus: Sendable, Hashable, Codable, Equatable {
    public static let reading = TrackStatus(1)
    public static let planning = TrackStatus(2)
    public static let completed = TrackStatus(3)
    public static let paused = TrackStatus(4)
    public static let dropped = TrackStatus(5)
    public static let rereading = TrackStatus(6)
    public static let none = TrackStatus(7)

    public static let defaultStatuses: [TrackStatus] = [
        .reading, .planning, .completed, .rereading, .paused, .dropped
    ]

    public var rawValue: Int

    public init(_ rawValue: Int) {
        self.rawValue = rawValue
    }

    public var localizationKey: String {
        switch rawValue {
        case 1: return "TRACK_READING"
        case 2: return "TRACK_PLANNING"
        case 3: return "TRACK_COMPLETED"
        case 4: return "TRACK_PAUSED"
        case 5: return "TRACK_DROPPED"
        case 6: return "TRACK_REREADING"
        default: return "UNKNOWN"
        }
    }
}
