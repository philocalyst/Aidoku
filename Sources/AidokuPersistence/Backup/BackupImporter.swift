//
//  BackupImporter.swift
//  AidokuPersistence
//
//  Restores wire-compatible Backup into the GRDB store.
//  Order mirrors BackupManager.doRestore (manga → categories → library → history →
//  chapters → updates/sessions → tracks → custom sources).
//

import Foundation
import GRDB

public enum BackupError: Error, Sendable, Hashable {
    case manga
    case categories
    case library
    case history
    case chapters
    case sessions
    case updates
    case track
    case sources
    case decode
    case io(String)
}

public struct BackupImportResult: Sendable {
    public var restoredSettings: [String: JsonAnyValue]
    public var sourceLists: [String]
    /// Source ids referenced by backup that still need an install (no custom config).
    public var missingSourceIds: [String]
    /// Custom sources that were written (caller may need to reload source manager).
    public var customSourcesRestored: Bool

    public init(
        restoredSettings: [String: JsonAnyValue] = [:],
        sourceLists: [String] = [],
        missingSourceIds: [String] = [],
        customSourcesRestored: Bool = false
    ) {
        self.restoredSettings = restoredSettings
        self.sourceLists = sourceLists
        self.missingSourceIds = missingSourceIds
        self.customSourcesRestored = customSourcesRestored
    }
}

public struct BackupImporter: Sendable {
    private let dbWriter: any DatabaseWriter

    public init(dbWriter: any DatabaseWriter) {
        self.dbWriter = dbWriter
    }

    public init(database: AppDatabase) {
        self.dbWriter = database.dbWriter
    }

    public func importFrom(url: URL) throws -> BackupImportResult {
        guard let backup = Backup.load(from: url) else {
            throw BackupError.decode
        }
        return try restore(backup)
    }

    public func importFrom(data: Data) throws -> BackupImportResult {
        guard let backup = Backup.decode(from: data) else {
            throw BackupError.decode
        }
        return try restore(backup)
    }

    /// Full restore. Throws `BackupError` for partial failures.
    @discardableResult
    public func restore(_ backup: Backup) throws -> BackupImportResult {
        var result = BackupImportResult()

        // Settings + source lists are returned for the app layer (UserDefaults / SourceManager).
        if let settings = backup.settings {
            result.restoredSettings = settings
        }
        result.sourceLists = backup.sourceLists ?? []

        try dbWriter.write { db in
            // 1. Manga
            if let backupManga = backup.manga {
                try MangaRecord.deleteAll(db)
                for item in backupManga {
                    var record = item.toRecord()
                    try record.insert(db)
                }
            }

            // 2. Categories
            if let backupCategories = backup.categories {
                try CategoryRecord.deleteAll(db)
                for category in backupCategories {
                    var record = category.toRecord()
                    try record.insert(db)
                }
            }

            // 3. Library (+ category links)
            if let backupLibrary = backup.library {
                try LibraryMangaRecord.deleteAll(db)

                let categoryByTitle = Dictionary(
                    try CategoryRecord.fetchAll(db).compactMap { cat -> (String, Int64)? in
                        guard let id = cat.id else { return nil }
                        return (cat.title, id)
                    },
                    uniquingKeysWith: { first, _ in first }
                )

                for item in backupLibrary {
                    // only attach if manga exists
                    let mangaExists = try MangaRecord
                        .filter(
                            MangaRecord.Columns.sourceId == item.sourceId
                                && MangaRecord.Columns.id == item.mangaId
                        )
                        .fetchCount(db) > 0
                    guard mangaExists else { continue }

                    var lib = item.toRecord()
                    try lib.insert(db)

                    if let categories = item.categories, !categories.isEmpty {
                        for title in categories {
                            guard let catId = categoryByTitle[title] else { continue }
                            let exists = try LibraryCategoryRecord
                                .filter(
                                    LibraryCategoryRecord.Columns.sourceId == item.sourceId
                                        && LibraryCategoryRecord.Columns.mangaId == item.mangaId
                                        && LibraryCategoryRecord.Columns.categoryId == catId
                                )
                                .fetchCount(db) > 0
                            if !exists {
                                let link = LibraryCategoryRecord(
                                    sourceId: item.sourceId,
                                    mangaId: item.mangaId,
                                    categoryId: catId
                                )
                                try link.insert(db)
                            }
                        }
                    }
                }
            }

            // 4. History
            if let backupHistory = backup.history {
                try HistoryRecord.deleteAll(db)
                for item in backupHistory {
                    var record = item.toRecord()
                    try record.insert(db)
                }
            }

            // 5. Chapters (need manga; link conceptually to history via keys)
            if let backupChapters = backup.chapters {
                try ChapterRecord.deleteAll(db)
                for item in backupChapters {
                    let mangaExists = try MangaRecord
                        .filter(
                            MangaRecord.Columns.sourceId == item.sourceId
                                && MangaRecord.Columns.id == item.mangaId
                        )
                        .fetchCount(db) > 0
                    guard mangaExists else { continue }
                    var record = item.toRecord()
                    try record.insert(db)
                }
            }

            // 6. Updates (need chapters for FK)
            if let backupUpdates = backup.updates {
                try MangaUpdateRecord.deleteAll(db)
                for item in backupUpdates {
                    let chapterExists = try ChapterRecord
                        .filter(
                            ChapterRecord.Columns.sourceId == item.sourceId
                                && ChapterRecord.Columns.mangaId == item.mangaId
                                && ChapterRecord.Columns.id == item.chapterId
                        )
                        .fetchCount(db) > 0
                    guard chapterExists else { continue }
                    var record = item.toRecord()
                    try record.insert(db)
                }
            }

            // 7. Sessions (need history for FK)
            if let backupSessions = backup.readingSessions {
                try ReadingSessionRecord.deleteAll(db)
                for item in backupSessions {
                    guard item.endDate > item.startDate, item.pagesRead > 0 else { continue }
                    let historyExists = try HistoryRecord
                        .filter(
                            HistoryRecord.Columns.sourceId == item.sourceId
                                && HistoryRecord.Columns.mangaId == item.mangaId
                                && HistoryRecord.Columns.chapterId == item.chapterId
                        )
                        .fetchCount(db) > 0
                    guard historyExists else { continue }
                    var record = item.toRecord()
                    try record.insert(db)
                }
            }

            // 8. Tracks
            if let backupTrackItems = backup.trackItems {
                try TrackRecord.deleteAll(db)
                for item in backupTrackItems {
                    var record = item.toRecord()
                    try record.insert(db)
                }
            }

            // 9. Custom sources only (items with config)
            if let sourceItems = backup.sources {
                var customRestored = false
                for item in sourceItems {
                    guard item.config != nil else { continue }
                    try SourceRecord
                        .filter(SourceRecord.Columns.id == item.id)
                        .deleteAll(db)
                    if var record = item.toRecord() {
                        try record.insert(db)
                        customRestored = true
                    }
                }
                result.customSourcesRestored = customRestored
            }
        }

        // Missing sources: referenced ids without an installed source row.
        if let sourceItems = backup.sources {
            let installed = Set(try dbWriter.read { db in
                try SourceRecord.fetchAll(db).map(\.id)
            })
            result.missingSourceIds = sourceItems
                .map(\.id)
                .filter { !installed.contains($0) }
        }

        return result
    }
}
