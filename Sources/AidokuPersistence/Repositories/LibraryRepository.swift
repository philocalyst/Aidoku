//
//  LibraryRepository.swift
//  AidokuPersistence
//
//  Parity with CoreDataManager+LibraryManga.
//

import AidokuDomain
import Foundation
import GRDB

public struct LibraryRepository: Sendable {
    private let dbWriter: any DatabaseWriter

    public init(dbWriter: any DatabaseWriter) {
        self.dbWriter = dbWriter
    }

    public func clear() throws {
        try dbWriter.write { db in
            try LibraryMangaRecord.deleteAll(db)
        }
    }

    public func getAll(sourceId: String) throws -> [LibraryMangaDTO] {
        try dbWriter.read { db in
            let rows = try LibraryMangaRecord
                .filter(LibraryMangaRecord.Columns.sourceId == sourceId)
                .fetchAll(db)
            return try rows.map { try Self.enrich($0, db: db) }
        }
    }

    public func get(sourceId: String, mangaId: String) throws -> LibraryMangaDTO? {
        try dbWriter.read { db in
            guard let row = try LibraryMangaRecord
                .filter(
                    LibraryMangaRecord.Columns.sourceId == sourceId
                        && LibraryMangaRecord.Columns.mangaId == mangaId
                )
                .fetchOne(db)
            else { return nil }
            return try Self.enrich(row, db: db)
        }
    }

    public func get(id: MangaID) throws -> LibraryMangaDTO? {
        try get(sourceId: id.sourceID.rawValue, mangaId: id.mangaKey)
    }

    /// All library entries, optionally filtered by category title.
    public func getAll(category: String? = nil) throws -> [LibraryMangaDTO] {
        try dbWriter.read { db in
            let rows: [LibraryMangaRecord]
            if let category {
                rows = try LibraryMangaRecord.fetchAll(
                    db,
                    sql: """
                        SELECT l.* FROM libraryManga l
                        INNER JOIN libraryCategory lc
                          ON lc.sourceId = l.sourceId AND lc.mangaId = l.mangaId
                        INNER JOIN category c ON c.id = lc.categoryId
                        WHERE c.title = ?
                        """,
                    arguments: [category]
                )
            } else {
                rows = try LibraryMangaRecord.fetchAll(db)
            }
            return try rows.map { try Self.enrich($0, db: db) }
        }
    }

    /// Full library list as Domain `LibraryEntry` (manga + unread counts).
    public func getEntries(category: String? = nil) throws -> [LibraryEntry] {
        try dbWriter.read { db in
            try Self.fetchEntries(db: db, category: category)
        }
    }

    public func has(sourceId: String, mangaId: String) throws -> Bool {
        try dbWriter.read { db in
            try LibraryMangaRecord
                .filter(
                    LibraryMangaRecord.Columns.sourceId == sourceId
                        && LibraryMangaRecord.Columns.mangaId == mangaId
                )
                .fetchCount(db) > 0
        }
    }

    public func setOpened(sourceId: String, mangaId: String, date: Date = Date()) throws {
        try dbWriter.write { db in
            guard var row = try LibraryMangaRecord
                .filter(
                    LibraryMangaRecord.Columns.sourceId == sourceId
                        && LibraryMangaRecord.Columns.mangaId == mangaId
                )
                .fetchOne(db)
            else { return }
            row.lastOpened = date
            try row.update(db)
        }
    }

    public func setRead(sourceId: String, mangaId: String, date: Date = Date()) throws {
        try dbWriter.write { db in
            guard var row = try LibraryMangaRecord
                .filter(
                    LibraryMangaRecord.Columns.sourceId == sourceId
                        && LibraryMangaRecord.Columns.mangaId == mangaId
                )
                .fetchOne(db)
            else { return }
            row.lastRead = date
            try row.update(db)
        }
    }

    /// Add manga (creating if needed) with chapters to the library.
    public func addToLibrary(
        manga: MangaRecordDTO,
        chapters: [ChapterDTO] = [],
        lastChapterDate: Date? = nil
    ) throws {
        try dbWriter.write { db in
            // ensure manga row
            if try MangaRecord
                .filter(
                    MangaRecord.Columns.sourceId == manga.id.sourceID.rawValue
                        && MangaRecord.Columns.id == manga.id.mangaKey
                )
                .fetchCount(db) == 0
            {
                var record = MangaRecord.from(dto: manga)
                try record.insert(db)
            }

            let sourceId = manga.id.sourceID.rawValue
            let mangaId = manga.id.mangaKey

            if try LibraryMangaRecord
                .filter(
                    LibraryMangaRecord.Columns.sourceId == sourceId
                        && LibraryMangaRecord.Columns.mangaId == mangaId
                )
                .fetchCount(db) == 0
            {
                let now = Date()
                var lib = LibraryMangaRecord(
                    sourceId: sourceId,
                    mangaId: mangaId,
                    dateAdded: now,
                    lastOpened: now,
                    lastUpdated: now.addingTimeInterval(-5),
                    lastUpdatedChapters: now.addingTimeInterval(-5),
                    lastChapter: lastChapterDate ?? chapters.compactMap(\.dateUploaded).max(),
                    lastRead: now
                )
                try lib.insert(db)
            }

            // set chapters if provided
            if !chapters.isEmpty {
                // Inline setChapters logic using same db connection
                _ = try setChaptersInTransaction(chapters, sourceId: sourceId, mangaId: mangaId, db: db)
            }
        }
    }

    public func addToLibrary(domain: MangaDTO, chapters: [ChapterDTO] = []) throws {
        let dto = MangaRecordDTO(
            id: domain.id,
            title: domain.title,
            author: domain.author,
            artist: domain.artist,
            description: domain.description,
            tags: domain.tags,
            coverURL: domain.coverURL,
            url: domain.url,
            status: domain.status,
            contentRating: domain.contentRating,
            viewerRaw: ViewerRaw(domain: domain.viewer).rawValue
        )
        try addToLibrary(manga: dto, chapters: chapters)
    }

    public func remove(sourceId: String, mangaId: String) throws {
        try dbWriter.write { db in
            try LibraryMangaRecord
                .filter(
                    LibraryMangaRecord.Columns.sourceId == sourceId
                        && LibraryMangaRecord.Columns.mangaId == mangaId
                )
                .deleteAll(db)
        }
    }

    // MARK: - Shared entry query (used by observation)

    static func fetchEntries(db: Database, category: String? = nil) throws -> [LibraryEntry] {
        let libraryRows: [LibraryMangaRecord]
        if let category {
            libraryRows = try LibraryMangaRecord.fetchAll(
                db,
                sql: """
                    SELECT l.* FROM libraryManga l
                    INNER JOIN libraryCategory lc
                      ON lc.sourceId = l.sourceId AND lc.mangaId = l.mangaId
                    INNER JOIN category c ON c.id = lc.categoryId
                    WHERE c.title = ?
                    ORDER BY l.lastOpened DESC
                    """,
                arguments: [category]
            )
        } else {
            libraryRows = try LibraryMangaRecord
                .order(LibraryMangaRecord.Columns.lastOpened.desc)
                .fetchAll(db)
        }

        return try libraryRows.compactMap { lib -> LibraryEntry? in
            guard let manga = try MangaRecord
                .filter(
                    MangaRecord.Columns.sourceId == lib.sourceId
                        && MangaRecord.Columns.id == lib.mangaId
                )
                .fetchOne(db)
            else { return nil }

            let categories = try categoryTitles(sourceId: lib.sourceId, mangaId: lib.mangaId, db: db)
            let unread = try unreadCount(sourceId: lib.sourceId, mangaId: lib.mangaId, db: db)

            return LibraryEntry(
                manga: manga.toDomain(),
                dateAdded: lib.dateAdded,
                lastOpened: lib.lastOpened,
                lastRead: lib.lastRead,
                lastUpdated: lib.lastUpdated,
                unreadCount: unread,
                categoryTitles: categories
            )
        }
    }

    // MARK: - Helpers

    private static func enrich(_ row: LibraryMangaRecord, db: Database) throws -> LibraryMangaDTO {
        let titles = try categoryTitles(sourceId: row.sourceId, mangaId: row.mangaId, db: db)
        return row.toDTO(categoryTitles: titles)
    }

    private static func categoryTitles(sourceId: String, mangaId: String, db: Database) throws -> [String] {
        try String.fetchAll(
            db,
            sql: """
                SELECT c.title FROM category c
                INNER JOIN libraryCategory lc ON lc.categoryId = c.id
                WHERE lc.sourceId = ? AND lc.mangaId = ?
                ORDER BY c.sort ASC
                """,
            arguments: [sourceId, mangaId]
        )
    }

    private static func unreadCount(sourceId: String, mangaId: String, db: Database) throws -> Int {
        try Int.fetchOne(
            db,
            sql: """
                SELECT COUNT(*) FROM chapter c
                LEFT JOIN history h
                  ON h.sourceId = c.sourceId AND h.mangaId = c.mangaId AND h.chapterId = c.id
                WHERE c.sourceId = ? AND c.mangaId = ?
                  AND c.locked = 0
                  AND (h.chapterId IS NULL OR h.completed = 0)
                """,
            arguments: [sourceId, mangaId]
        ) ?? 0
    }

    private func setChaptersInTransaction(
        _ chapters: [ChapterDTO],
        sourceId: String,
        mangaId: String,
        db: Database
    ) throws -> [ChapterDTO] {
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
                    try object.delete(db)
                    continue
                }
                let becameUnlocked = object.locked && !match.element.locked
                if becameUnlocked {
                    try object.delete(db)
                } else {
                    var updated = match.element
                    updated.sourceOrder = match.offset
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
            let key = chapter.id.chapterKey
            let already = try ChapterRecord
                .filter(
                    ChapterRecord.Columns.sourceId == sourceId
                        && ChapterRecord.Columns.mangaId == mangaId
                        && ChapterRecord.Columns.id == key
                )
                .fetchCount(db) > 0
            if already { continue }
            var dto = chapter
            dto.id = ChapterID(sourceKey: sourceId, mangaKey: mangaId, chapterKey: key)
            dto.sourceOrder = offset
            var record = ChapterRecord.from(domain: dto)
            try record.insert(db)
            created.append(record.toDomain())
        }
        return created
    }
}
