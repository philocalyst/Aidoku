//
//  MediaType.swift
//  AidokuDomain
//

/// Media format / type used primarily by trackers.
public enum MediaType: Int, Codable, Sendable, CaseIterable, Hashable {
    case unknown = 0
    case manga = 1
    case manhwa = 2
    case manhua = 3
    case novel = 4
    case oneShot = 5
    case oel = 6
    case comic = 7
    case book = 8

    public var stringValue: String {
        switch self {
        case .unknown: "unknown"
        case .manga: "manga"
        case .manhwa: "manhwa"
        case .manhua: "manhua"
        case .novel: "novel"
        case .oneShot: "oneShot"
        case .oel: "oel"
        case .comic: "comic"
        case .book: "book"
        }
    }
}
