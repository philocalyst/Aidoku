//
//  EditedKeys.swift
//  AidokuDomain
//

import Foundation

/// Bit flags marking which manga fields the user has manually edited
/// (so automatic refresh should not overwrite them).
public struct EditedKeys: OptionSet, Hashable, Codable, Sendable {
    public let rawValue: Int32

    public init(rawValue: Int32) {
        self.rawValue = rawValue
    }

    public static let title = Self(rawValue: 1 << 0)
    public static let authors = Self(rawValue: 1 << 1)
    public static let artists = Self(rawValue: 1 << 2)
    public static let description = Self(rawValue: 1 << 3)
    public static let tags = Self(rawValue: 1 << 4)
    public static let cover = Self(rawValue: 1 << 5)
    public static let url = Self(rawValue: 1 << 6)
    public static let status = Self(rawValue: 1 << 7)
    public static let contentRating = Self(rawValue: 1 << 8)
    public static let viewer = Self(rawValue: 1 << 9)
    public static let neverUpdate = Self(rawValue: 1 << 10)

    public static let all: Self = [
        .title, .authors, .artists, .description, .tags,
        .cover, .url, .status, .contentRating, .viewer, .neverUpdate,
    ]
}
