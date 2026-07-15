//
//  BackupReadingSession.swift
//  AidokuBackup
//

import Foundation

/// Wire-compatible reading-session record.
public struct BackupReadingSession: Codable, Hashable, Sendable {
    public var pagesRead: Int
    public var startDate: Date
    public var endDate: Date

    public var sourceId: String
    public var mangaId: String
    public var chapterId: String

    public init(
        pagesRead: Int,
        startDate: Date,
        endDate: Date,
        sourceId: String,
        mangaId: String,
        chapterId: String
    ) {
        self.pagesRead = pagesRead
        self.startDate = startDate
        self.endDate = endDate
        self.sourceId = sourceId
        self.mangaId = mangaId
        self.chapterId = chapterId
    }

    /// Sessions must have a positive page count and end after start.
    public var isValid: Bool {
        endDate > startDate && pagesRead > 0
    }
}
