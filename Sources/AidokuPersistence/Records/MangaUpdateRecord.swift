//
//  MangaUpdateRecord.swift
//  AidokuPersistence
//

import AidokuDomain
import Foundation
import GRDB

public struct MangaUpdateRecord: Codable, FetchableRecord, MutablePersistableRecord, Sendable, Hashable {
    public static let databaseTableName = "mangaUpdate"

    public var sourceId: String
    public var mangaId: String
    public var chapterId: String
    public var date: Date
    public var viewed: Bool

    public init(
        sourceId: String,
        mangaId: String,
        chapterId: String,
        date: Date = .now,
        viewed: Bool = false
    ) {
        self.sourceId = sourceId
        self.mangaId = mangaId
        self.chapterId = chapterId
        self.date = date
        self.viewed = viewed
    }

    public enum Columns: String, ColumnExpression {
        case sourceId, mangaId, chapterId, date, viewed
    }
}

extension MangaUpdateRecord {
    public var chapterID: ChapterID {
        ChapterID(sourceKey: sourceId, mangaKey: mangaId, chapterKey: chapterId)
    }

    public func toDTO() -> MangaUpdateDTO {
        MangaUpdateDTO(id: chapterID, date: date, viewed: viewed)
    }

    public static func from(dto: MangaUpdateDTO) -> MangaUpdateRecord {
        MangaUpdateRecord(
            sourceId: dto.id.sourceID.rawValue,
            mangaId: dto.id.mangaKey,
            chapterId: dto.id.chapterKey,
            date: dto.date,
            viewed: dto.viewed
        )
    }
}
