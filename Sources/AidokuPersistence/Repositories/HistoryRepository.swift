//
//  HistoryRepository.swift
//  AidokuPersistence
//
//  Parity with CoreDataManager+History.
//

import AidokuDomain
import Foundation
import GRDB

public struct HistoryRepository: Sendable {
    private let dbWriter: any DatabaseWriter

    public init(dbWriter: any DatabaseWriter) {
        self.dbWriter = dbWriter
    }

    public func clear() throws {
        try dbWriter.write { db in
            try HistoryRecord.deleteAll(db)
        }
    }

    /// Remove history for manga that are not in the library.
    public func clearExcludingLibrary() throws {
        try dbWriter.write { db in
            try db.execute(sql: """
                DELETE FROM history
                WHERE NOT EXISTS (
                    SELECT 1 FROM libraryManga l
                    WHERE l.sourceId = history.sourceId AND l.mangaId = history.mangaId
                )
                """)
        }
    }

    public func getAll() throws -> [HistoryDTO] {
        try dbWriter.read { db in
            try HistoryRecord.fetchAll(db).map { $0.toDTO() }
        }
    }

    public func getAll(sourceId: String) throws -> [HistoryDTO] {
        try dbWriter.read { db in
            try HistoryRecord
                .filter(HistoryRecord.Columns.sourceId == sourceId)
                .fetchAll(db)
                .map { $0.toDTO() }
        }
    }

    public func get(sourceId: String, mangaId: String, chapterId: String) throws -> HistoryDTO? {
        try dbWriter.read { db in
            try fetch(db: db, sourceId: sourceId, mangaId: mangaId, chapterId: chapterId)?.toDTO()
        }
    }

    public func get(id: ChapterID) throws -> HistoryDTO? {
        try get(sourceId: id.sourceID.rawValue, mangaId: id.mangaKey, chapterId: id.chapterKey)
    }

    public func getRecent(limit: Int, offset: Int = 0) throws -> [HistoryDTO] {
        try dbWriter.read { db in
            try HistoryRecord
                .order(HistoryRecord.Columns.dateRead.desc)
                .limit(limit, offset: offset)
                .fetchAll(db)
                .map { $0.toDTO() }
        }
    }

    public func has(sourceId: String, mangaId: String, chapterId: String) throws -> Bool {
        try dbWriter.read { db in
            try HistoryRecord
                .filter(
                    HistoryRecord.Columns.sourceId == sourceId
                        && HistoryRecord.Columns.mangaId == mangaId
                        && HistoryRecord.Columns.chapterId == chapterId
                )
                .fetchCount(db) > 0
        }
    }

    public func has(sourceId: String, mangaId: String) throws -> Bool {
        try dbWriter.read { db in
            try HistoryRecord
                .filter(
                    HistoryRecord.Columns.sourceId == sourceId
                        && HistoryRecord.Columns.mangaId == mangaId
                )
                .fetchCount(db) > 0
        }
    }

    public func getForManga(sourceId: String, mangaId: String) throws -> [HistoryDTO] {
        try dbWriter.read { db in
            try HistoryRecord
                .filter(
                    HistoryRecord.Columns.sourceId == sourceId
                        && HistoryRecord.Columns.mangaId == mangaId
                )
                .fetchAll(db)
                .map { $0.toDTO() }
        }
    }

    public func remove(sourceId: String, mangaId: String) throws {
        try dbWriter.write { db in
            try HistoryRecord
                .filter(
                    HistoryRecord.Columns.sourceId == sourceId
                        && HistoryRecord.Columns.mangaId == mangaId
                )
                .deleteAll(db)
        }
    }

    public func remove(sourceId: String, mangaId: String, chapterIds: [String]) throws {
        try dbWriter.write { db in
            for chapterId in chapterIds {
                try HistoryRecord
                    .filter(
                        HistoryRecord.Columns.sourceId == sourceId
                            && HistoryRecord.Columns.mangaId == mangaId
                            && HistoryRecord.Columns.chapterId == chapterId
                    )
                    .deleteAll(db)
            }
        }
    }

    public func remove(ids: [ChapterID]) throws {
        try dbWriter.write { db in
            for id in ids {
                try HistoryRecord
                    .filter(
                        HistoryRecord.Columns.sourceId == id.sourceID.rawValue
                            && HistoryRecord.Columns.mangaId == id.mangaKey
                            && HistoryRecord.Columns.chapterId == id.chapterKey
                    )
                    .deleteAll(db)
            }
        }
    }

    @discardableResult
    public func getOrCreate(sourceId: String, mangaId: String, chapterId: String) throws -> HistoryDTO {
        try dbWriter.write { db in
            if let existing = try fetch(db: db, sourceId: sourceId, mangaId: mangaId, chapterId: chapterId) {
                return existing.toDTO()
            }
            var record = HistoryRecord(sourceId: sourceId, mangaId: mangaId, chapterId: chapterId)
            try record.insert(db)
            return record.toDTO()
        }
    }

    /// Returns map of chapterId → (page: -1 if completed else progress, date: unix seconds or -1).
    /// Also deduplicates and is a no-op for linking (relational keys already match).
    public func getReadingHistory(sourceId: String, mangaId: String) throws -> ReadingHistoryMap {
        try dbWriter.write { db in
            let objects = try HistoryRecord
                .filter(
                    HistoryRecord.Columns.sourceId == sourceId
                        && HistoryRecord.Columns.mangaId == mangaId
                )
                .fetchAll(db)

            var historyDict: ReadingHistoryMap = [:]
            for history in objects {
                if historyDict[history.chapterId] != nil {
                    try history.delete(db)
                    continue
                }
                historyDict[history.chapterId] = (
                    history.completed ? -1 : history.progress,
                    Int(history.dateRead.timeIntervalSince1970)
                )
            }
            return historyDict
        }
    }

    public func getProgress(
        sourceId: String,
        mangaId: String,
        chapterId: String
    ) throws -> (completed: Bool, progress: Int?) {
        guard let history = try get(sourceId: sourceId, mangaId: mangaId, chapterId: chapterId) else {
            return (false, nil)
        }
        return (history.completed, history.progress)
    }

    public func setProgress(
        _ progress: Int,
        sourceId: String,
        mangaId: String,
        chapterId: String,
        totalPages: Int? = nil,
        scrollPosition: Double? = nil,
        dateRead: Date? = nil,
        completed: Bool? = nil
    ) throws {
        try dbWriter.write { db in
            var record: HistoryRecord
            if let existing = try fetch(db: db, sourceId: sourceId, mangaId: mangaId, chapterId: chapterId) {
                record = existing
            } else {
                record = HistoryRecord(sourceId: sourceId, mangaId: mangaId, chapterId: chapterId)
                try record.insert(db)
            }
            record.progress = progress
            record.dateRead = dateRead ?? Date()
            if let totalPages { record.total = totalPages }
            if let scrollPosition { record.scrollPosition = scrollPosition }
            if let completed { record.completed = completed }
            try record.update(db)
        }
    }

    public func setCompleted(ids: [ChapterID], date: Date = Date()) throws {
        try dbWriter.write { db in
            for id in ids {
                var record: HistoryRecord
                if let existing = try fetch(
                    db: db,
                    sourceId: id.sourceID.rawValue,
                    mangaId: id.mangaKey,
                    chapterId: id.chapterKey
                ) {
                    record = existing
                    guard !record.completed else { continue }
                } else {
                    record = HistoryRecord(
                        sourceId: id.sourceID.rawValue,
                        mangaId: id.mangaKey,
                        chapterId: id.chapterKey
                    )
                    try record.insert(db)
                }
                record.completed = true
                record.dateRead = date
                try record.update(db)
            }
        }
    }

    @discardableResult
    public func setCompleted(
        sourceId: String,
        mangaId: String,
        chapterIds: [String],
        date: Date = Date()
    ) throws -> Bool {
        var success = false
        try dbWriter.write { db in
            for chapterId in chapterIds {
                var record: HistoryRecord
                if let existing = try fetch(db: db, sourceId: sourceId, mangaId: mangaId, chapterId: chapterId) {
                    record = existing
                    guard !record.completed else { continue }
                } else {
                    record = HistoryRecord(sourceId: sourceId, mangaId: mangaId, chapterId: chapterId)
                    try record.insert(db)
                }
                record.completed = true
                record.dateRead = date
                try record.update(db)
                success = true
            }
        }
        return success
    }

    public func getEarliestReadDate(sourceId: String, mangaId: String) throws -> Date? {
        try dbWriter.read { db in
            try HistoryRecord
                .filter(
                    HistoryRecord.Columns.sourceId == sourceId
                        && HistoryRecord.Columns.mangaId == mangaId
                        && HistoryRecord.Columns.completed == true
                )
                .order(HistoryRecord.Columns.dateRead.asc)
                .fetchOne(db)?
                .dateRead
        }
    }

    /// Highest completed chapter/volume number based on display mode.
    public func getHighestReadNumber(
        sourceId: String,
        mangaId: String,
        displayMode: ChapterTitleDisplayMode = .default
    ) throws -> Float? {
        try dbWriter.read { db in
            let sqlChapter = """
                SELECT c.chapter, c.volume FROM history h
                INNER JOIN chapter c
                  ON c.sourceId = h.sourceId AND c.mangaId = h.mangaId AND c.id = h.chapterId
                WHERE h.sourceId = ? AND h.mangaId = ? AND h.completed = 1
                ORDER BY c.chapter DESC NULLS LAST
                LIMIT 1
                """
            let sqlVolume = """
                SELECT c.chapter, c.volume FROM history h
                INNER JOIN chapter c
                  ON c.sourceId = h.sourceId AND c.mangaId = h.mangaId AND c.id = h.chapterId
                WHERE h.sourceId = ? AND h.mangaId = ? AND h.completed = 1
                ORDER BY c.volume DESC NULLS LAST
                LIMIT 1
                """

            switch displayMode {
            case .default, .chapterNumber:
                guard let row = try Row.fetchOne(db, sql: sqlChapter, arguments: [sourceId, mangaId]) else {
                    return nil
                }
                if displayMode == .chapterNumber {
                    if let chapter: Double = row["chapter"], chapter > 0 {
                        return Float(chapter)
                    }
                    if let volume: Double = row["volume"] {
                        return Float(volume)
                    }
                    return nil
                } else {
                    if let chapter: Double = row["chapter"] {
                        return Float(chapter)
                    }
                    return nil
                }
            case .volumeNumber:
                guard let row = try Row.fetchOne(db, sql: sqlVolume, arguments: [sourceId, mangaId]) else {
                    return nil
                }
                if let volume: Double = row["volume"], volume > 0 {
                    return Float(volume)
                }
                if let chapter: Double = row["chapter"] {
                    return Float(chapter)
                }
                return nil
            }
        }
    }

    // MARK: - Internal

    func fetch(db: Database, sourceId: String, mangaId: String, chapterId: String) throws -> HistoryRecord? {
        try HistoryRecord
            .filter(
                HistoryRecord.Columns.sourceId == sourceId
                    && HistoryRecord.Columns.mangaId == mangaId
                    && HistoryRecord.Columns.chapterId == chapterId
            )
            .fetchOne(db)
    }
}
