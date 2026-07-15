//
//  BackupHistory.swift
//  AidokuBackup
//

import Foundation

/// Wire-compatible history record.
public struct BackupHistory: Codable, Hashable, Sendable {
    public var dateRead: Date
    public var sourceId: String
    public var chapterId: String
    public var mangaId: String
    public var progress: Int?
    public var total: Int?
    public var completed: Bool

    public init(
        dateRead: Date,
        sourceId: String,
        chapterId: String,
        mangaId: String,
        progress: Int? = nil,
        total: Int? = nil,
        completed: Bool
    ) {
        self.dateRead = dateRead
        self.sourceId = sourceId
        self.chapterId = chapterId
        self.mangaId = mangaId
        self.progress = progress
        self.total = total
        self.completed = completed
    }
}
