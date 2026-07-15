//
//  LibraryObservation.swift
//  AidokuPersistence
//
//  ValueObservation wrappers for reactive library lists.
//

import AidokuDomain
import Foundation
import GRDB

public enum LibraryObservation {
    /// Observation that emits full library entries whenever library / manga / history / category data changes.
    public static func libraryEntries(category: String? = nil) -> ValueObservation<ValueReducers.Fetch<[LibraryEntry]>> {
        ValueObservation.tracking { db in
            try LibraryRepository.fetchEntries(db: db, category: category)
        }
    }

    /// Observation for library manga DTOs only (no unread join).
    public static func libraryManga(category: String? = nil) -> ValueObservation<ValueReducers.Fetch<[LibraryMangaDTO]>> {
        ValueObservation.tracking { db in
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
                        ORDER BY l.lastOpened DESC
                        """,
                    arguments: [category]
                )
            } else {
                rows = try LibraryMangaRecord
                    .order(LibraryMangaRecord.Columns.lastOpened.desc)
                    .fetchAll(db)
            }
            return try rows.map { row in
                let titles = try String.fetchAll(
                    db,
                    sql: """
                        SELECT c.title FROM category c
                        INNER JOIN libraryCategory lc ON lc.categoryId = c.id
                        WHERE lc.sourceId = ? AND lc.mangaId = ?
                        ORDER BY c.sort ASC
                        """,
                    arguments: [row.sourceId, row.mangaId]
                )
                return row.toDTO(categoryTitles: titles)
            }
        }
    }

    /// Observation for category titles (non-group), sorted.
    public static func categoryTitles(excludeFilterGroups: Bool = true) -> ValueObservation<ValueReducers.Fetch<[String]>> {
        ValueObservation.tracking { db in
            var request = CategoryRecord
                .order(CategoryRecord.Columns.sort.asc)
            if excludeFilterGroups {
                request = request.filter(CategoryRecord.Columns.isGroup == false)
            }
            return try request.fetchAll(db).map(\.title)
        }
    }
}

// MARK: - AppDatabase convenience

extension AppDatabase {
    /// Fetch library entries once (snapshot).
    public func libraryEntries(category: String? = nil) throws -> [LibraryEntry] {
        try reader.read { db in
            try LibraryRepository.fetchEntries(db: db, category: category)
        }
    }

    /// ValueObservation for library entries — use with `.values(in:)` or `.start(in:onError:onChange:)`.
    public func libraryEntriesObservation(category: String? = nil) -> ValueObservation<ValueReducers.Fetch<[LibraryEntry]>> {
        LibraryObservation.libraryEntries(category: category)
    }

    /// ValueObservation for category titles.
    public func categoryTitlesObservation(excludeFilterGroups: Bool = true) -> ValueObservation<ValueReducers.Fetch<[String]>> {
        LibraryObservation.categoryTitles(excludeFilterGroups: excludeFilterGroups)
    }
}
