//
//  BackupTrackItem.swift
//  AidokuBackup
//

import Foundation

/// Wire-compatible tracker link record.
public struct BackupTrackItem: Codable, Hashable, Sendable {
    public var id: String
    public var trackerId: String
    public var mangaId: String
    public var sourceId: String
    public var title: String?
    public var chapterOffset: Int?

    public init(
        id: String,
        trackerId: String,
        mangaId: String,
        sourceId: String,
        title: String? = nil,
        chapterOffset: Int? = nil
    ) {
        self.id = id
        self.trackerId = trackerId
        self.mangaId = mangaId
        self.sourceId = sourceId
        self.title = title
        self.chapterOffset = chapterOffset
    }
}
