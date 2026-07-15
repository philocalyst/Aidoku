//
//  TrackerInfo.swift
//  AidokuDomain
//

/// Static capability description for a tracker implementation.
public struct TrackerInfo: Hashable, Codable, Sendable {
    public var supportedStatuses: [TrackStatus]
    public var scoreType: TrackScoreType
    /// Option list pairs `(label, score)` when `scoreType == .optionList`.
    public var scoreOptions: [(String, Int)]

    public init(
        supportedStatuses: [TrackStatus] = TrackStatus.defaultStatuses,
        scoreType: TrackScoreType = .tenPoint,
        scoreOptions: [(String, Int)] = []
    ) {
        self.supportedStatuses = supportedStatuses
        self.scoreType = scoreType
        self.scoreOptions = scoreOptions
    }

    // Manual Codable because tuples aren't Codable.
    private enum CodingKeys: String, CodingKey {
        case supportedStatuses, scoreType, scoreOptionLabels, scoreOptionValues
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        supportedStatuses = try c.decode([TrackStatus].self, forKey: .supportedStatuses)
        scoreType = try c.decode(TrackScoreType.self, forKey: .scoreType)
        let labels = try c.decodeIfPresent([String].self, forKey: .scoreOptionLabels) ?? []
        let values = try c.decodeIfPresent([Int].self, forKey: .scoreOptionValues) ?? []
        scoreOptions = zip(labels, values).map { ($0, $1) }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(supportedStatuses, forKey: .supportedStatuses)
        try c.encode(scoreType, forKey: .scoreType)
        try c.encode(scoreOptions.map(\.0), forKey: .scoreOptionLabels)
        try c.encode(scoreOptions.map(\.1), forKey: .scoreOptionValues)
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
        hasher.combine(scoreOptions.map(\.0))
        hasher.combine(scoreOptions.map(\.1))
    }
}
