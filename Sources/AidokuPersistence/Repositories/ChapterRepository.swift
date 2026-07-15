//
//  ChapterRepository.swift
//  AidokuPersistence
//
//  Parity with CoreDataManager+Chapter.
//

import AidokuDomain
import Foundation
import GRDB

public struct ChapterRepository: Sendable {
    private let dbWriter: any DatabaseWriter

    public init(dbWriter: any DatabaseWriter) {
        self.dbWriter = dbWriter
    }

    public func clear() throws {
        try dbWriter.write { db in
            try ChapterRecord.deleteAll(db)
        }
    }

    public func getAll() throws -> [ChapterDTO] {
        try dbWriter.read { db in
            try ChapterRecord.fetchAll(db).map { $0.toDomain() }
        }
    }

    public func getAll(sourceId: String) throws -> [ChapterDTO] {
        try dbWriter.read { db in
            try ChapterRecord
                .filter(ChapterRecord.Columns.sourceId == sourceId)
                .fetchAll(db)
                .map { $0.toDomain() }
        }
    }

    public func get(sourceId: String, mangaId: String, chapterId: String) throws -> ChapterDTO? {
        try dbWriter.read { db in
            try fetch(db: db, sourceId: sourceId, mangaId: mangaId, chapterId: chapterId)?.toDomain()
        }
    }

    public func get(id: ChapterID) throws -> ChapterDTO? {
        try get(sourceId: id.sourceID.rawValue, mangaId: id.mangaKey, chapterId: id.chapterKey)
    }

    /// Chapters for a manga, ordered by `sourceOrder` ascending.
    public func get(sourceId: String, mangaId: String) throws -> [ChapterDTO] {
        try dbWriter.read { db in
            try ChapterRecord
                .filter(
                    ChapterRecord.Columns.sourceId == sourceId
                        && ChapterRecord.Columns.mangaId == mangaId
                )
                .order(ChapterRecord.Columns.sourceOrder.asc)
                .fetchAll(db)
                .map { $0.toDomain() }
        }
    }

    public func has(sourceId: String, mangaId: String, chapterId: String) throws -> Bool {
        try dbWriter.read { db in
            try ChapterRecord
                .filter(
                    ChapterRecord.Columns.sourceId == sourceId
                        && ChapterRecord.Columns.mangaId == mangaId
                        && ChapterRecord.Columns.id == chapterId
                )
                .fetchCount(db) > 0
        }
    }

    @discardableResult
    public func create(_ dto: ChapterDTO) throws -> ChapterDTO {
        try dbWriter.write { db in
            var record = ChapterRecord.from(domain: dto)
            try record.insert(db)
            return record.toDomain()
        }
    }

    /// Removes chapters for manga that are not tied to local files.
    public func removeChapters(sourceId: String, mangaId: String) throws {
        try dbWriter.write { db in
            let chapters = try ChapterRecord
                .filter(
                    ChapterRecord.Columns.sourceId == sourceId
                        && ChapterRecord.Columns.mangaId == mangaId
                )
                .fetchAll(db)
            for chapter in chapters {
                let hasFile = try LocalFileInfoRecord
                    .filter(
                        LocalFileInfoRecord.Columns.chapterSourceId == chapter.sourceId
                            && LocalFileInfoRecord.Columns.chapterMangaId == chapter.mangaId
                            && LocalFileInfoRecord.Columns.chapterId == chapter.id
                    )
                    .fetchCount(db) > 0
                if !hasFile {
                    try chapter.delete(db)
                }
            }
        }
    }

    /// Replace chapter list for a manga (create / update / delete).
    /// Unlocked chapters that were previously locked are treated as new.
    /// - Returns: Newly created chapters.
    @discardableResult
    public func setChapters(
        _ chapters: [ChapterDTO],
        sourceId: String,
        mangaId: String
    ) throws -> [ChapterDTO] {
        try dbWriter.write { db in
            // Ensure parent manga exists.
            guard try MangaRecord
                .filter(MangaRecord.Columns.sourceId == sourceId && MangaRecord.Columns.id == mangaId)
                .fetchCount(db) > 0
            else {
                return []
            }

            var incoming = Array(chapters.enumerated())
            let existing = try ChapterRecord
                .filter(
                    ChapterRecord.Columns.sourceId == sourceId
                        && ChapterRecord.Columns.mangaId == mangaId
                )
                .fetchAll(db)

            var seenIds = Set<String>()
            var created: [ChapterDTO] = []

            for var object in existing {
                if let match = incoming.first(where: { $0.element.id.chapterKey == object.id }) {
                    let (inserted, _) = seenIds.insert(object.id)
                    if !inserted {
                        try object.delete(db) // duplicate
                        continue
                    }
                    let becameUnlocked = object.locked && !match.element.locked
                    if becameUnlocked {
                        try object.delete(db)
                    } else {
                        var updated = match.element
                        // force sourceOrder from enumeration
                        updated.sourceOrder = match.offset
                        // ensure keys
                        updated.id = ChapterID(sourceKey: sourceId, mangaKey: mangaId, chapterKey: match.element.id.chapterKey)
                        object.apply(domain: updated)
                        try object.update(db)
                        incoming.removeAll { $0.element.id.chapterKey == object.id }
                    }
                } else {
                    try object.delete(db)
                }
            }

            for (offset, chapter) in incoming {
                let chapterKey = chapter.id.chapterKey
                let already = try ChapterRecord
                    .filter(
                        ChapterRecord.Columns.sourceId == sourceId
                            && ChapterRecord.Columns.mangaId == mangaId
                            && ChapterRecord.Columns.id == chapterKey
                    )
                    .fetchCount(db) > 0
                if already { continue }

                var dto = chapter
                dto.id = ChapterID(sourceKey: sourceId, mangaKey: mangaId, chapterKey: chapterKey)
                dto.sourceOrder = offset
                var record = ChapterRecord.from(domain: dto)
                try record.insert(db)
                created.append(record.toDomain())
            }
            return created
        }
    }

    /// Unread chapter count with optional language / scanlator filters.
    public func unreadCount(
        sourceId: String,
        mangaId: String,
        lang: String? = nil,
        scanlators: [String]? = nil
    ) throws -> Int {
        try dbWriter.read { db in
            let scanlators: [String]? = (scanlators?.isEmpty ?? true) ? nil : scanlators
            var sql = """
                SELECT COUNT(*) FROM chapter c
                LEFT JOIN history h
                  ON h.sourceId = c.sourceId AND h.mangaId = c.mangaId AND h.chapterId = c.id
                WHERE c.sourceId = ? AND c.mangaId = ?
                  AND c.locked = 0
                  AND (h.chapterId IS NULL OR h.completed = 0)
                """
            var args: [any DatabaseValueConvertible] = [sourceId, mangaId]
            if let lang {
                sql += " AND c.lang = ?"
                args.append(lang)
            }
            if let scanlators {
                // Match scanlator IN list OR (scanlator IS NULL AND list contains '')
                let placeholders = scanlators.map { _ in "?" }.joined(separator: ", ")
                sql += " AND ((c.scanlator IN (\(placeholders))) OR (c.scanlator IS NULL AND ? = 1))"
                args.append(contentsOf: scanlators)
                args.append(scanlators.contains("") ? 1 : 0)
            }
            return try Int.fetchOne(db, sql: sql, arguments: StatementArguments(args)) ?? 0
        }
    }

    public func readCount(
        sourceId: String,
        mangaId: String,
        lang: String? = nil,
        scanlators: [String]? = nil
    ) throws -> Int {
        try dbWriter.read { db in
            var sql = """
                SELECT COUNT(*) FROM chapter c
                INNER JOIN history h
                  ON h.sourceId = c.sourceId AND h.mangaId = c.mangaId AND h.chapterId = c.id
                WHERE c.sourceId = ? AND c.mangaId = ?
                  AND h.completed = 1
                """
            var args: [any DatabaseValueConvertible] = [sourceId, mangaId]
            if let lang {
                sql += " AND c.lang = ?"
                args.append(lang)
            }
            if let scanlators, !scanlators.isEmpty {
                let placeholders = scanlators.map { _ in "?" }.joined(separator: ", ")
                sql += " AND ((c.scanlator IN (\(placeholders))) OR (c.scanlator IS NULL AND ? = 1))"
                args.append(contentsOf: scanlators)
                args.append(scanlators.contains("") ? 1 : 0)
            }
            return try Int.fetchOne(db, sql: sql, arguments: StatementArguments(args)) ?? 0
        }
    }

    // MARK: - Internal

    func fetch(db: Database, sourceId: String, mangaId: String, chapterId: String) throws -> ChapterRecord? {
        try ChapterRecord
            .filter(
                ChapterRecord.Columns.sourceId == sourceId
                    && ChapterRecord.Columns.mangaId == mangaId
                    && ChapterRecord.Columns.id == chapterId
            )
            .fetchOne(db)
    }
}
