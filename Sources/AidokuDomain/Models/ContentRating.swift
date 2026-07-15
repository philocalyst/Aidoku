//
//  ContentRating.swift
//  AidokuDomain
//

/// Content maturity rating for a series.
///
/// Raw values match backup / Core Data `nsfw` storage.
public enum ContentRating: Int, Codable, Sendable, CaseIterable, Hashable {
    case safe = 0
    case suggestive = 1
    case nsfw = 2

    public var stringValue: String {
        switch self {
        case .safe: "safe"
        case .suggestive: "suggestive"
        case .nsfw: "nsfw"
        }
    }

    public init?(stringValue: String) {
        switch stringValue {
        case "safe": self = .safe
        case "suggestive": self = .suggestive
        case "nsfw": self = .nsfw
        default: return nil
        }
    }
}
