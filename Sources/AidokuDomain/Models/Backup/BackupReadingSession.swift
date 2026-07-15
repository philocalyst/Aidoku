//
//  BackupReadingSession.swift
//  AidokuDomain
//

import Foundation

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

    public var chapterID: ChapterID {
        ChapterID(sourceKey: sourceId, mangaKey: mangaId, chapterKey: chapterId)
    }

    public func toReadingSession() -> ReadingSession {
        ReadingSession(
            chapterID: chapterID,
            pagesRead: pagesRead,
            startDate: startDate,
            endDate: endDate
        )
    }

    public init(from session: ReadingSession) {
        self.init(
            pagesRead: session.pagesRead,
            startDate: session.startDate,
            endDate: session.endDate,
            sourceId: session.chapterID.sourceKey,
            mangaId: session.chapterID.mangaKey,
            chapterId: session.chapterID.chapterKey
        )
    }
}
