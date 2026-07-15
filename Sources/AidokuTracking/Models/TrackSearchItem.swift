//
//  TrackSearchItem.swift
//  AidokuTracking
//

import AidokuDomain
import Foundation

/// A search result from a tracker.
public struct TrackSearchItem: Sendable, Hashable, Codable, Equatable {
    public let id: String
    public var title: String?
    public var coverUrl: String?
    public var description: String?
    public var status: PublishingStatus?
    public var type: MediaType?
    public var tracked: Bool

    public init(
        id: String,
        title: String? = nil,
        coverUrl: String? = nil,
        description: String? = nil,
        status: PublishingStatus? = nil,
        type: MediaType? = nil,
        tracked: Bool = false
    ) {
        self.id = id
        self.title = title
        self.coverUrl = coverUrl
        self.description = description
        self.status = status
        self.type = type
        self.tracked = tracked
    }
}
