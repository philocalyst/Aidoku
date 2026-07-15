//
//  TrackerID.swift
//  AidokuDomain
//

/// Unique identifier for a tracking service (AniList, MAL, Komga, …).
public struct TrackerID: Hashable, Equatable, Codable, Sendable, RawRepresentable, CustomStringConvertible {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public init(_ rawValue: String) {
        self.rawValue = rawValue
    }

    public var description: String { rawValue }
}

extension TrackerID: ExpressibleByStringLiteral {
    public init(stringLiteral value: String) {
        self.init(value)
    }
}
