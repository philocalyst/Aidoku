//
//  PublishingStatus.swift
//  AidokuDomain
//

/// Series publishing lifecycle status.
///
/// Raw values match backup / Core Data storage.
public enum PublishingStatus: Int, Codable, Sendable, CaseIterable, Hashable {
    case unknown = 0
    case ongoing = 1
    case completed = 2
    case cancelled = 3
    case hiatus = 4
    case notPublished = 5

    public var stringValue: String {
        switch self {
        case .unknown: "unknown"
        case .ongoing: "ongoing"
        case .completed: "completed"
        case .cancelled: "cancelled"
        case .hiatus: "hiatus"
        case .notPublished: "notPublished"
        }
    }

    public init?(stringValue: String) {
        switch stringValue {
        case "unknown": self = .unknown
        case "ongoing": self = .ongoing
        case "completed": self = .completed
        case "cancelled": self = .cancelled
        case "hiatus": self = .hiatus
        case "notPublished", "not_published": self = .notPublished
        default: return nil
        }
    }
}
