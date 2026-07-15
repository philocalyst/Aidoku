//
//  TrackSearchItem.swift
//  AidokuDomain
//

/// A tracker search result used when linking a series.
public struct TrackSearchItem: Hashable, Codable, Sendable, Identifiable {
    public var id: String
    public var title: String?
    public var coverURL: String?
    public var description: String?
    public var status: PublishingStatus?
    public var type: MediaType?
    public var tracked: Bool

    public init(
        id: String,
        title: String? = nil,
        coverURL: String? = nil,
        description: String? = nil,
        status: PublishingStatus? = nil,
        type: MediaType? = nil,
        tracked: Bool = false
    ) {
        self.id = id
        self.title = title
        self.coverURL = coverURL
        self.description = description
        self.status = status
        self.type = type
        self.tracked = tracked
    }
}
