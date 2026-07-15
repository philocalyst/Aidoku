//
//  BackupUpdate.swift
//  AidokuBackup
//

import Foundation

/// Wire-compatible manga-update notification record.
public struct BackupUpdate: Codable, Hashable, Sendable {
    public var date: Date
    public var viewed: Bool
    public var sourceId: String
    public var mangaId: String
    public var chapterId: String

    public init(
        date: Date,
        viewed: Bool,
        sourceId: String,
        mangaId: String,
        chapterId: String
    ) {
        self.date = date
        self.viewed = viewed
        self.sourceId = sourceId
        self.mangaId = mangaId
        self.chapterId = chapterId
    }
}
