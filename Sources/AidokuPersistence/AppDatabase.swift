//
//  AppDatabase.swift
//  AidokuPersistence
//
//  Single SQLite store via GRDB DatabasePool. No CloudKit.
//  Schema mirrors Shared Core Data model 0.8.3 (Cloud + Local configurations).
//

import Foundation
import GRDB

/// Central database handle for Aidoku persistence.
public final class AppDatabase: Sendable {
    /// Writer used for all mutations. Also implements `DatabaseReader`.
    public let dbWriter: any DatabaseWriter

    /// Schema version identifier (tracks GRDB migrator versions).
    public static let schemaVersion = "0.8.3-grdb-1"

    // MARK: - Init

    public init(_ dbWriter: any DatabaseWriter) throws {
        self.dbWriter = dbWriter
        try migrator.migrate(dbWriter)
    }

    /// Production opener: `DatabasePool` at the given file URL.
    public static func open(at url: URL) throws -> AppDatabase {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        var config = Configuration()
        config.prepareDatabase { db in
            try db.execute(sql: "PRAGMA foreign_keys = ON")
        }
        let pool = try DatabasePool(path: url.path, configuration: config)
        return try AppDatabase(pool)
    }

    /// Convenience for Application Support default path.
    public static func openDefault(fileName: String = "Aidoku.sqlite") throws -> AppDatabase {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return try open(at: support.appendingPathComponent(fileName))
    }

    /// In-memory database for unit tests.
    public static func empty() throws -> AppDatabase {
        var config = Configuration()
        config.prepareDatabase { db in
            try db.execute(sql: "PRAGMA foreign_keys = ON")
        }
        let queue = try DatabaseQueue(configuration: config)
        return try AppDatabase(queue)
    }

    public var reader: any DatabaseReader { dbWriter }

    // MARK: - Repositories

    public var manga: MangaRepository { MangaRepository(dbWriter: dbWriter) }
    public var chapter: ChapterRepository { ChapterRepository(dbWriter: dbWriter) }
    public var history: HistoryRepository { HistoryRepository(dbWriter: dbWriter) }
    public var library: LibraryRepository { LibraryRepository(dbWriter: dbWriter) }
    public var category: CategoryRepository { CategoryRepository(dbWriter: dbWriter) }
    public var track: TrackRepository { TrackRepository(dbWriter: dbWriter) }
    public var source: SourceRepository { SourceRepository(dbWriter: dbWriter) }
    public var mangaUpdate: MangaUpdateRepository { MangaUpdateRepository(dbWriter: dbWriter) }
    public var insights: InsightsRepository { InsightsRepository(dbWriter: dbWriter) }
    public var localFileInfo: LocalFileInfoRepository { LocalFileInfoRepository(dbWriter: dbWriter) }
    public var readingSession: ReadingSessionRepository { ReadingSessionRepository(dbWriter: dbWriter) }

    // MARK: - Migrator

    private var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()

        // v1: full 0.8.3 schema
        migrator.registerMigration("v1_schema_0_8_3") { db in
            try db.create(table: "manga") { t in
                t.column("sourceId", .text).notNull()
                t.column("id", .text).notNull()
                t.column("title", .text).notNull().defaults(to: "")
                t.column("author", .text)
                t.column("artist", .text)
                t.column("desc", .text)
                t.column("tags", .text) // JSON [String]
                t.column("cover", .text)
                t.column("url", .text)
                t.column("status", .integer).notNull().defaults(to: 0)
                t.column("nsfw", .integer).notNull().defaults(to: 0)
                t.column("viewer", .integer).notNull().defaults(to: 0)
                t.column("neverUpdate", .boolean).notNull().defaults(to: false)
                t.column("nextUpdateTime", .datetime)
                t.column("chapterFlags", .integer).notNull().defaults(to: 0)
                t.column("langFilter", .text)
                t.column("scanlatorFilter", .text) // JSON [String]
                t.column("editedKeys", .integer).notNull().defaults(to: 0)
                t.primaryKey(["sourceId", "id"])
            }

            try db.create(table: "chapter") { t in
                t.column("sourceId", .text).notNull()
                t.column("mangaId", .text).notNull()
                t.column("id", .text).notNull()
                t.column("title", .text)
                t.column("scanlator", .text)
                t.column("url", .text)
                t.column("lang", .text).notNull().defaults(to: "en")
                t.column("chapter", .double)
                t.column("volume", .double)
                t.column("dateUploaded", .datetime)
                t.column("thumbnail", .text)
                t.column("locked", .boolean).notNull().defaults(to: false)
                t.column("sourceOrder", .integer).notNull().defaults(to: 0)
                t.primaryKey(["sourceId", "mangaId", "id"])
                t.foreignKey(
                    ["sourceId", "mangaId"],
                    references: "manga",
                    columns: ["sourceId", "id"],
                    onDelete: .cascade
                )
            }
            try db.create(
                index: "chapter_manga_order",
                on: "chapter",
                columns: ["sourceId", "mangaId", "sourceOrder"]
            )

            try db.create(table: "history") { t in
                t.column("sourceId", .text).notNull()
                t.column("mangaId", .text).notNull()
                t.column("chapterId", .text).notNull()
                t.column("dateRead", .datetime).notNull()
                t.column("progress", .integer).notNull().defaults(to: -1)
                t.column("total", .integer).notNull().defaults(to: 0)
                t.column("completed", .boolean).notNull().defaults(to: false)
                t.column("scrollPosition", .double)
                t.primaryKey(["sourceId", "mangaId", "chapterId"])
                // History may exist without a chapter row (Core Data Nullify), so no hard FK.
            }
            try db.create(
                index: "history_manga",
                on: "history",
                columns: ["sourceId", "mangaId"]
            )
            try db.create(
                index: "history_dateRead",
                on: "history",
                columns: ["dateRead"]
            )

            try db.create(table: "libraryManga") { t in
                t.column("sourceId", .text).notNull()
                t.column("mangaId", .text).notNull()
                t.column("dateAdded", .datetime).notNull()
                t.column("lastOpened", .datetime).notNull()
                t.column("lastUpdated", .datetime).notNull()
                t.column("lastUpdatedChapters", .datetime).notNull()
                t.column("lastChapter", .datetime)
                t.column("lastRead", .datetime)
                t.primaryKey(["sourceId", "mangaId"])
                t.foreignKey(
                    ["sourceId", "mangaId"],
                    references: "manga",
                    columns: ["sourceId", "id"],
                    onDelete: .cascade
                )
            }

            try db.create(table: "category") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("title", .text).notNull().unique()
                t.column("sort", .integer).notNull().defaults(to: 0)
                t.column("isGroup", .boolean).notNull().defaults(to: false)
                t.column("data", .blob)
            }

            try db.create(table: "libraryCategory") { t in
                t.column("sourceId", .text).notNull()
                t.column("mangaId", .text).notNull()
                t.column("categoryId", .integer).notNull()
                    .references("category", onDelete: .cascade)
                t.primaryKey(["sourceId", "mangaId", "categoryId"])
                t.foreignKey(
                    ["sourceId", "mangaId"],
                    references: "libraryManga",
                    columns: ["sourceId", "mangaId"],
                    onDelete: .cascade
                )
            }

            try db.create(table: "track") { t in
                t.column("trackerId", .text).notNull()
                t.column("sourceId", .text).notNull()
                t.column("mangaId", .text).notNull()
                t.column("id", .text).notNull() // remote track id
                t.column("title", .text)
                t.column("chapterOffset", .integer).notNull().defaults(to: 0)
                t.primaryKey(["trackerId", "sourceId", "mangaId"])
            }
            try db.create(
                index: "track_manga",
                on: "track",
                columns: ["sourceId", "mangaId"]
            )

            try db.create(table: "source") { t in
                t.column("id", .text).primaryKey()
                t.column("apiVersion", .text).notNull().defaults(to: "0.6")
                t.column("path", .text)
                t.column("listing", .integer).notNull().defaults(to: 0)
                t.column("customSource", .blob)
            }

            try db.create(table: "mangaUpdate") { t in
                t.column("sourceId", .text).notNull()
                t.column("mangaId", .text).notNull()
                t.column("chapterId", .text).notNull()
                t.column("date", .datetime).notNull()
                t.column("viewed", .boolean).notNull().defaults(to: false)
                t.primaryKey(["sourceId", "mangaId", "chapterId"])
                // Cascade with chapter when present (Core Data Cascade from Chapter → MangaUpdate).
                t.foreignKey(
                    ["sourceId", "mangaId", "chapterId"],
                    references: "chapter",
                    columns: ["sourceId", "mangaId", "id"],
                    onDelete: .cascade
                )
            }
            try db.create(
                index: "mangaUpdate_date",
                on: "mangaUpdate",
                columns: ["date"]
            )

            try db.create(table: "readingSession") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("sourceId", .text).notNull()
                t.column("mangaId", .text).notNull()
                t.column("chapterId", .text).notNull()
                t.column("startDate", .datetime).notNull()
                t.column("endDate", .datetime).notNull()
                t.column("pagesRead", .integer).notNull().defaults(to: 0)
                t.foreignKey(
                    ["sourceId", "mangaId", "chapterId"],
                    references: "history",
                    columns: ["sourceId", "mangaId", "chapterId"],
                    onDelete: .cascade
                )
            }
            try db.create(
                index: "readingSession_endDate",
                on: "readingSession",
                columns: ["endDate"]
            )

            try db.create(table: "localFileInfo") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("path", .text).notNull().defaults(to: "")
                t.column("dateCreated", .datetime)
                t.column("dateModified", .datetime)
                t.column("mangaSourceId", .text)
                t.column("mangaId", .text)
                t.column("chapterSourceId", .text)
                t.column("chapterMangaId", .text)
                t.column("chapterId", .text)
            }
            try db.create(
                index: "localFileInfo_manga",
                on: "localFileInfo",
                columns: ["mangaSourceId", "mangaId"]
            )
            try db.create(
                index: "localFileInfo_chapter",
                on: "localFileInfo",
                columns: ["chapterSourceId", "chapterMangaId", "chapterId"]
            )
        }

        return migrator
    }
}
