//
//  ReadingSessionRepository.swift
//  AidokuPersistence
//
//  Parity with CoreDataManager+ReadingSession session CRUD.
//  Insights queries live in InsightsRepository.
//

import AidokuDomain
import Foundation
import GRDB

public struct ReadingSessionRepository: Sendable {
    private let dbWriter: any DatabaseWriter

    public init(dbWriter: any DatabaseWriter) {
        self.dbWriter = dbWriter
    }

    public func clear() throws {
        try dbWriter.write { db in
            try ReadingSessionRecord.deleteAll(db)
        }
    }

    public func getAll() throws -> [ReadingSessionDTO] {
        try dbWriter.read { db in
            try ReadingSessionRecord.fetchAll(db).map { $0.toDTO() }
        }
    }

    /// Creates a reading session, ensuring history exists.
    public func create(
        chapterId: ChapterID,
        startDate: Date,
        endDate: Date,
        pagesRead: Int
    ) throws {
        try dbWriter.write { db in
            let sourceId = chapterId.sourceID.rawValue
            let mangaId = chapterId.mangaKey
            let chId = chapterId.chapterKey

            var history: HistoryRecord
            if let existing = try HistoryRecord
                .filter(
                    HistoryRecord.Columns.sourceId == sourceId
                        && HistoryRecord.Columns.mangaId == mangaId
                        && HistoryRecord.Columns.chapterId == chId
                )
                .fetchOne(db)
            {
                history = existing
                if history.dateRead == .distantPast {
                    history.dateRead = endDate
                    try history.update(db)
                }
            } else {
                history = HistoryRecord(
                    sourceId: sourceId,
                    mangaId: mangaId,
                    chapterId: chId,
                    dateRead: endDate
                )
                try history.insert(db)
            }

            var session = ReadingSessionRecord(
                sourceId: sourceId,
                mangaId: mangaId,
                chapterId: chId,
                startDate: startDate,
                endDate: endDate,
                pagesRead: pagesRead
            )
            try session.insert(db)
        }
    }
}
