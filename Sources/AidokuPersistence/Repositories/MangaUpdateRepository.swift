//
//  MangaUpdateRepository.swift
//  AidokuPersistence
//
//  Parity with CoreDataManager+MangaUpdates.
//

import AidokuDomain
import Foundation
import GRDB

public struct MangaUpdateRepository: Sendable {
    private let dbWriter: any DatabaseWriter

    public init(dbWriter: any DatabaseWriter) {
        self.dbWriter = dbWriter
    }

    public func clear() throws {
        try dbWriter.write { db in
            try MangaUpdateRecord.deleteAll(db)
        }
    }

    public func getAll() throws -> [MangaUpdateDTO] {
        try dbWriter.read { db in
            try MangaUpdateRecord.fetchAll(db).map { $0.toDTO() }
        }
    }

    public func get(sourceId: String, mangaId: String, chapterId: String) throws -> MangaUpdateDTO? {
        try dbWriter.read { db in
            try MangaUpdateRecord
                .filter(
                    MangaUpdateRecord.Columns.sourceId == sourceId
                        && MangaUpdateRecord.Columns.mangaId == mangaId
                        && MangaUpdateRecord.Columns.chapterId == chapterId
                )
                .fetchOne(db)?
                .toDTO()
        }
    }

    public func getRecent(limit: Int, offset: Int = 0) throws -> [MangaUpdateDTO] {
        try dbWriter.read { db in
            try MangaUpdateRecord
                .order(MangaUpdateRecord.Columns.date.desc)
                .limit(limit, offset: offset)
                .fetchAll(db)
                .map { $0.toDTO() }
        }
    }

    public func has(sourceId: String, mangaId: String, chapterId: String) throws -> Bool {
        try get(sourceId: sourceId, mangaId: mangaId, chapterId: chapterId) != nil
    }

    /// Creates a manga update if the chapter exists and update does not already exist.
    public func create(sourceId: String, mangaId: String, chapterId: String, date: Date = Date()) throws {
        try dbWriter.write { db in
            let exists = try MangaUpdateRecord
                .filter(
                    MangaUpdateRecord.Columns.sourceId == sourceId
                        && MangaUpdateRecord.Columns.mangaId == mangaId
                        && MangaUpdateRecord.Columns.chapterId == chapterId
                )
                .fetchCount(db) > 0
            if exists { return }

            // FK requires chapter row
            let chapterExists = try ChapterRecord
                .filter(
                    ChapterRecord.Columns.sourceId == sourceId
                        && ChapterRecord.Columns.mangaId == mangaId
                        && ChapterRecord.Columns.id == chapterId
                )
                .fetchCount(db) > 0
            guard chapterExists else { return }

            var record = MangaUpdateRecord(
                sourceId: sourceId,
                mangaId: mangaId,
                chapterId: chapterId,
                date: date,
                viewed: false
            )
            try record.insert(db)
        }
    }

    public func remove(updates: [ChapterID]) throws {
        guard !updates.isEmpty else { return }
        try dbWriter.write { db in
            for id in updates {
                try MangaUpdateRecord
                    .filter(
                        MangaUpdateRecord.Columns.sourceId == id.sourceID.rawValue
                            && MangaUpdateRecord.Columns.mangaId == id.mangaKey
                            && MangaUpdateRecord.Columns.chapterId == id.chapterKey
                    )
                    .deleteAll(db)
            }
        }
    }

    public func getUnviewed(sourceId: String, mangaId: String) throws -> [MangaUpdateDTO] {
        try dbWriter.read { db in
            try MangaUpdateRecord
                .filter(
                    MangaUpdateRecord.Columns.sourceId == sourceId
                        && MangaUpdateRecord.Columns.mangaId == mangaId
                        && MangaUpdateRecord.Columns.viewed == false
                )
                .fetchAll(db)
                .map { $0.toDTO() }
        }
    }

    @discardableResult
    public func setViewed(
        viewed: Bool = true,
        sourceId: String,
        mangaId: String
    ) throws -> [MangaUpdateDTO] {
        try dbWriter.write { db in
            var rows = try MangaUpdateRecord
                .filter(
                    MangaUpdateRecord.Columns.sourceId == sourceId
                        && MangaUpdateRecord.Columns.mangaId == mangaId
                        && MangaUpdateRecord.Columns.viewed == false
                )
                .fetchAll(db)
            if rows.isEmpty { return [] }
            for i in rows.indices {
                rows[i].viewed = viewed
                try rows[i].update(db)
            }
            return rows.map { $0.toDTO() }
        }
    }
}
