//
//  TrackScoreType.swift
//  AidokuTracking
//

/// Available scoring types for a tracker.
public enum TrackScoreType: Sendable, Hashable, Codable {
    /// Integer 1...10
    case tenPoint
    /// Integer 1...100
    case hundredPoint
    /// Float 1...10 stored as integer 1...100
    case tenPointDecimal
    /// Score chosen from a list of options
    case optionList
}
