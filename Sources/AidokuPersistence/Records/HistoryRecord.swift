//
//  HistoryRecord.swift
//  AidokuPersistence
//

import AidokuDomain
import Foundation
import GRDB

public struct HistoryRecord: Codable, FetchableRecord, MutablePersistableRecord, Sendable, Hashable {
    public static let databaseTableName = "history"

    public var sourceId: String
    public var mangaId: String
    public var chapterId: String
    public var dateRead: Date
    public var progress: Int
    public var total: Int
    public var completed: Bool
    public var scrollPosition: Double?

    public init(
        sourceId: String,
        mangaId: String,
        chapterId: String,
        dateRead: Date = .distantPast,
        progress: Int = -1,
        total: Int = 0,
        completed: Bool = false,
        scrollPosition: Double? = nil
    ) {
        self.sourceId = sourceId
        self.mangaId = mangaId
        self.chapterId = chapterId
        self.dateRead = dateRead
        self.progress = progress
        self.total = total
        self.completed = completed
        self.scrollPosition = scrollPosition
    }

    public enum Columns: String, ColumnExpression {
        case sourceId, mangaId, chapterId, dateRead, progress, total, completed, scrollPosition
    }
}

extension HistoryRecord {
    public var chapterID: ChapterID {
        ChapterID(sourceKey: sourceId, mangaKey: mangaId, chapterKey: chapterId)
    }

    public func toDTO() -> HistoryDTO {
        HistoryDTO(
            id: chapterID,
            dateRead: dateRead,
            progress: progress,
            total: total,
            completed: completed,
            scrollPosition: scrollPosition
        )
    }

    public static func from(dto: HistoryDTO) -> HistoryRecord {
        HistoryRecord(
            sourceId: dto.id.sourceID.rawValue,
            mangaId: dto.id.mangaKey,
            chapterId: dto.id.chapterKey,
            dateRead: dto.dateRead,
            progress: dto.progress,
            total: dto.total,
            completed: dto.completed,
            scrollPosition: dto.scrollPosition
        )
    }
}
