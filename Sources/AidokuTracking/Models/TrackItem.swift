//
//  TrackItem.swift
//  AidokuTracking
//

import Foundation

/// A linked tracker entry for a local manga.
public struct TrackItem: Sendable, Hashable, Codable, Equatable {
    public let id: String
    public let trackerId: String
    public let sourceId: String
    public let mangaId: String
    public var title: String?
    public var state: TrackState?
    public var chapterOffset: Int

    public init(
        id: String,
        trackerId: String,
        sourceId: String,
        mangaId: String,
        title: String? = nil,
        state: TrackState? = nil,
        chapterOffset: Int = 0
    ) {
        self.id = id
        self.trackerId = trackerId
        self.sourceId = sourceId
        self.mangaId = mangaId
        self.title = title
        self.state = state
        self.chapterOffset = chapterOffset
    }
}
