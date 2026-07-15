//
//  SourceContentRating.swift
//  AidokuDomain
//

/// Catalog-level content rating for a source (not a single series).
public enum SourceContentRating: Int, Codable, Sendable, CaseIterable, Hashable {
    case safe = 0
    case containsNsfw = 1
    case primarilyNsfw = 2

    public var stringValue: String {
        switch self {
        case .safe: "safe"
        case .containsNsfw: "containsNsfw"
        case .primarilyNsfw: "primarilyNsfw"
        }
    }

    public init?(stringValue: String) {
        switch stringValue {
        case "safe": self = .safe
        case "containsNsfw": self = .containsNsfw
        case "primarilyNsfw": self = .primarilyNsfw
        default: return nil
        }
    }
}
