//
//  TrackerInfo.swift
//  AidokuTracking
//

/// Configurable fields / capabilities of a tracker.
public struct TrackerInfo: Sendable, Hashable, Equatable {
    public let supportedStatuses: [TrackStatus]
    public let scoreType: TrackScoreType
    public var scoreOptions: [(String, Int)]

    public init(
        supportedStatuses: [TrackStatus],
        scoreType: TrackScoreType,
        scoreOptions: [(String, Int)] = []
    ) {
        self.supportedStatuses = supportedStatuses
        self.scoreType = scoreType
        self.scoreOptions = scoreOptions
    }

    public static func == (lhs: TrackerInfo, rhs: TrackerInfo) -> Bool {
        lhs.supportedStatuses == rhs.supportedStatuses
            && lhs.scoreType == rhs.scoreType
            && lhs.scoreOptions.map(\.0) == rhs.scoreOptions.map(\.0)
            && lhs.scoreOptions.map(\.1) == rhs.scoreOptions.map(\.1)
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(supportedStatuses)
        hasher.combine(scoreType)
        for (label, value) in scoreOptions {
            hasher.combine(label)
            hasher.combine(value)
        }
    }
}
