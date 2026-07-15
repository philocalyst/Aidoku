//
//  BackupHistory.swift
//  AidokuDomain
//

import Foundation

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
        completed: Bool = false
    ) {
        self.dateRead = dateRead
        self.sourceId = sourceId
        self.chapterId = chapterId
        self.mangaId = mangaId
        self.progress = progress
        self.total = total
        self.completed = completed
    }

    public var chapterID: ChapterID {
        ChapterID(sourceKey: sourceId, mangaKey: mangaId, chapterKey: chapterId)
    }

    public func toHistoryEntry() -> HistoryEntry {
        HistoryEntry(
            chapterID: chapterID,
            date: dateRead,
            currentPage: progress.flatMap { $0 < 0 ? nil : $0 },
            totalPages: total.flatMap { $0 <= 0 ? nil : $0 },
            completed: completed
        )
    }

    public init(from entry: HistoryEntry) {
        self.init(
            dateRead: entry.date,
            sourceId: entry.chapterID.sourceKey,
            chapterId: entry.chapterID.chapterKey,
            mangaId: entry.chapterID.mangaKey,
            progress: entry.currentPage,
            total: entry.totalPages,
            completed: entry.completed
        )
    }
}
