//
//  MediaType.swift
//  AidokuTracking
//

/// Type/format of a tracked title.
public enum MediaType: Int, Codable, Sendable, Hashable {
    case unknown = 0
    case manga = 1
    case manhwa = 2
    case manhua = 3
    case novel = 4
    case oneShot = 5
    case oel = 6
    case comic = 7
    case book = 8
}
