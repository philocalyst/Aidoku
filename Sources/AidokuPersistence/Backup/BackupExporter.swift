//
//  BackupExporter.swift
//  AidokuPersistence
//
//  Builds a wire-compatible Backup from the GRDB store.
//

import Foundation
import GRDB

public struct BackupExportOptions: Sendable {
    public var automatic: Bool
    public var libraryEntries: Bool
    public var history: Bool
    public var chapters: Bool
    public var tracking: Bool
    public var readingSessions: Bool
    public var updates: Bool
    public var categories: Bool
    public var sourceLists: [String]
    public var settings: [String: JsonAnyValue]?
    public var name: String?
    public var version: String?

    public init(
        automatic: Bool = false,
        libraryEntries: Bool = true,
        history: Bool = true,
        chapters: Bool = true,
        tracking: Bool = true,
        readingSessions: Bool = true,
        updates: Bool = true,
        categories: Bool = true,
        sourceLists: [String] = [],
        settings: [String: JsonAnyValue]? = nil,
        name: String? = nil,
        version: String? = nil
    ) {
        self.automatic = automatic
        self.libraryEntries = libraryEntries
        self.history = history
        self.chapters = chapters
        self.tracking = tracking
        self.readingSessions = readingSessions
        self.updates = updates
        self.categories = categories
        self.sourceLists = sourceLists
        self.settings = settings
        self.name = name
        self.version = version
    }
}

public struct BackupExporter: Sendable {
    private let dbWriter: any DatabaseWriter

    public init(dbWriter: any DatabaseWriter) {
        self.dbWriter = dbWriter
    }

    public init(database: AppDatabase) {
        self.dbWriter = database.dbWriter
    }

    public func export(options: BackupExportOptions = .init()) throws -> Backup {
        try dbWriter.read { db in
            let library: [BackupLibraryManga]?
            if options.libraryEntries {
                let libs = try LibraryMangaRecord.fetchAll(db)
                library = try libs.map { lib in
                    let cats: [String]?
                    if options.categories {
                        cats = try String.fetchAll(
                            db,
                            sql: """
                                SELECT c.title FROM category c
                                INNER JOIN libraryCategory lc ON lc.categoryId = c.id
                                WHERE lc.sourceId = ? AND lc.mangaId = ?
                                """,
                            arguments: [lib.sourceId, lib.mangaId]
                        )
                    } else {
                        cats = nil
                    }
                    return BackupLibraryManga(record: lib, categories: cats)
                }
            } else {
                library = nil
            }

            let manga: [BackupManga]? = options.libraryEntries
                ? try MangaRecord.fetchAll(db).map(BackupManga.init(record:))
                : nil

            let history: [BackupHistory]? = options.history
                ? try HistoryRecord.fetchAll(db).map(BackupHistory.init(record:))
                : nil

            let chapters: [BackupChapter]? = options.chapters
                ? try ChapterRecord.fetchAll(db).map(BackupChapter.init(record:))
                : nil

            let trackItems: [BackupTrackItem]? = options.tracking
                ? try TrackRecord.fetchAll(db).map(BackupTrackItem.init(record:))
                : nil

            let readingSessions: [BackupReadingSession]? = options.readingSessions
                ? try ReadingSessionRecord.fetchAll(db).compactMap(BackupReadingSession.init(record:))
                : nil

            let updates: [BackupUpdate]? = options.updates
                ? try MangaUpdateRecord.fetchAll(db).map(BackupUpdate.init(record:))
                : nil

            let categories: [BackupCategory]? = options.categories
                ? try CategoryRecord.fetchAll(db).map(BackupCategory.init(record:))
                : nil

            // Always include sources list (matching BackupManager which always exports sources).
            let sources = try SourceRecord.fetchAll(db).map(BackupSource.init(record:))

            return Backup(
                library: library,
                history: history,
                manga: manga,
                chapters: chapters,
                trackItems: trackItems,
                readingSessions: readingSessions,
                updates: updates,
                categories: categories,
                sources: sources,
                sourceLists: options.sourceLists.isEmpty ? nil : options.sourceLists,
                settings: options.settings,
                date: Date(),
                name: options.name,
                automatic: options.automatic,
                version: options.version
            )
        }
    }

    /// Write backup as binary plist to `url`.
    public func export(to url: URL, options: BackupExportOptions = .init()) throws {
        let backup = try export(options: options)
        let data = try backup.encodeBinaryPlist()
        try data.write(to: url, options: .atomic)
    }
}
