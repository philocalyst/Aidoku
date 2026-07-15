//
//  TrackScoreType.swift
//  AidokuDomain
//

/// Scoring scale used by a tracker.
public enum TrackScoreType: String, Codable, Sendable, CaseIterable, Hashable {
    /// Integer 1…10.
    case tenPoint
    /// Integer 1…100.
    case hundredPoint
    /// Float 1…10 stored as integer 1…100.
    case tenPointDecimal
    /// Score chosen from a named option list.
    case optionList
}
