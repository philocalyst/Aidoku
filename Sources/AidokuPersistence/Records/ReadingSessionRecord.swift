//
//  ReadingSessionRecord.swift
//  AidokuPersistence
//

import AidokuDomain
import Foundation
import GRDB

public struct ReadingSessionRecord: Codable, FetchableRecord, MutablePersistableRecord, Sendable, Hashable {
    public static let databaseTableName = "readingSession"

    public var id: Int64?
    public var sourceId: String
    public var mangaId: String
    public var chapterId: String
    public var startDate: Date
    public var endDate: Date
    public var pagesRead: Int

    public init(
        id: Int64? = nil,
        sourceId: String,
        mangaId: String,
        chapterId: String,
        startDate: Date,
        endDate: Date,
        pagesRead: Int
    ) {
        self.id = id
        self.sourceId = sourceId
        self.mangaId = mangaId
        self.chapterId = chapterId
        self.startDate = startDate
        self.endDate = endDate
        self.pagesRead = pagesRead
    }

    public enum Columns: String, ColumnExpression {
        case id, sourceId, mangaId, chapterId, startDate, endDate, pagesRead
    }

    public mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

extension ReadingSessionRecord {
    public var chapterID: ChapterID {
        ChapterID(sourceKey: sourceId, mangaKey: mangaId, chapterKey: chapterId)
    }

    public func toDTO() -> ReadingSessionDTO {
        ReadingSessionDTO(
            id: id ?? 0,
            chapterId: chapterID,
            startDate: startDate,
            endDate: endDate,
            pagesRead: pagesRead
        )
    }

    public static func from(dto: ReadingSessionDTO) -> ReadingSessionRecord {
        ReadingSessionRecord(
            id: dto.id == 0 ? nil : dto.id,
            sourceId: dto.chapterId.sourceID.rawValue,
            mangaId: dto.chapterId.mangaKey,
            chapterId: dto.chapterId.chapterKey,
            startDate: dto.startDate,
            endDate: dto.endDate,
            pagesRead: dto.pagesRead
        )
    }
}
