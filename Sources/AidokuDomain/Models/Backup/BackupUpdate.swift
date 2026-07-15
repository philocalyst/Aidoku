//
//  BackupUpdate.swift
//  AidokuDomain
//

import Foundation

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

    public var chapterID: ChapterID {
        ChapterID(sourceKey: sourceId, mangaKey: mangaId, chapterKey: chapterId)
    }

    public func toMangaUpdate() -> MangaUpdate {
        MangaUpdate(chapterID: chapterID, date: date, viewed: viewed)
    }

    public init(from update: MangaUpdate) {
        self.init(
            date: update.date,
            viewed: update.viewed,
            sourceId: update.chapterID.sourceKey,
            mangaId: update.chapterID.mangaKey,
            chapterId: update.chapterID.chapterKey
        )
    }
}
