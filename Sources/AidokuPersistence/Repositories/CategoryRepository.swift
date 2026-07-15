//
//  CategoryRepository.swift
//  AidokuPersistence
//
//  Parity with CoreDataManager+Category.
//

import AidokuDomain
import Foundation
import GRDB

public struct CategoryRepository: Sendable {
    private let dbWriter: any DatabaseWriter

    public init(dbWriter: any DatabaseWriter) {
        self.dbWriter = dbWriter
    }

    public func clear() throws {
        try dbWriter.write { db in
            try CategoryRecord.deleteAll(db)
        }
    }

    public func get(title: String) throws -> CategoryDTO? {
        try dbWriter.read { db in
            try CategoryRecord
                .filter(CategoryRecord.Columns.title == title)
                .fetchOne(db)?
                .toDTO()
        }
    }

    public func getAll(sorted: Bool = true, groupsOnly: Bool = false) throws -> [CategoryDTO] {
        try dbWriter.read { db in
            var request = CategoryRecord.all()
            if groupsOnly {
                request = request.filter(CategoryRecord.Columns.isGroup == true)
            }
            if sorted {
                request = request
                    .order(CategoryRecord.Columns.isGroup.asc, CategoryRecord.Columns.sort.asc)
            }
            return try request.fetchAll(db).map { $0.toDTO() }
        }
    }

    public func getForManga(sourceId: String, mangaId: String) throws -> [CategoryDTO] {
        try dbWriter.read { db in
            try CategoryRecord.fetchAll(
                db,
                sql: """
                    SELECT c.* FROM category c
                    INNER JOIN libraryCategory lc ON lc.categoryId = c.id
                    WHERE lc.sourceId = ? AND lc.mangaId = ?
                    ORDER BY c.sort ASC
                    """,
                arguments: [sourceId, mangaId]
            ).map { $0.toDTO() }
        }
    }

    public func getTitles(sorted: Bool = true, excludeFilterGroups: Bool = true) throws -> [String] {
        try getAll(sorted: sorted)
            .filter { excludeFilterGroups ? !$0.isGroup : true }
            .map(\.title)
    }

    /// Filter groups are categories with `isGroup == true` and non-nil `data` (JSON filters).
    public func getFilterGroups() throws -> [FilterGroupDTO] {
        try getAll(groupsOnly: true).compactMap { cat in
            guard let data = cat.data else { return nil }
            return FilterGroupDTO(title: cat.title, filtersJSON: data)
        }
    }

    public func has(title: String) throws -> Bool {
        try dbWriter.read { db in
            try CategoryRecord
                .filter(CategoryRecord.Columns.title == title)
                .fetchCount(db) > 0
        }
    }

    @discardableResult
    public func create(title: String, group: Bool = false, data: Data? = nil) throws -> CategoryDTO {
        try dbWriter.write { db in
            let lastSort = try CategoryRecord
                .filter(CategoryRecord.Columns.isGroup == group)
                .order(CategoryRecord.Columns.sort.desc)
                .fetchOne(db)?
                .sort ?? -1
            var record = CategoryRecord(
                title: title,
                sort: lastSort + 1,
                isGroup: group,
                data: data
            )
            try record.insert(db)
            return record.toDTO()
        }
    }

    public func remove(title: String) throws {
        try dbWriter.write { db in
            try CategoryRecord
                .filter(CategoryRecord.Columns.title == title)
                .deleteAll(db)
            // re-pack sort indices
            let categories = try CategoryRecord
                .order(CategoryRecord.Columns.isGroup.asc, CategoryRecord.Columns.sort.asc)
                .fetchAll(db)
            for (index, var category) in categories.enumerated() where category.sort != index {
                category.sort = index
                try category.update(db)
            }
        }
    }

    @discardableResult
    public func rename(title: String, newTitle: String) throws -> Bool {
        try dbWriter.write { db in
            if try CategoryRecord.filter(CategoryRecord.Columns.title == newTitle).fetchCount(db) > 0 {
                return false
            }
            guard var object = try CategoryRecord
                .filter(CategoryRecord.Columns.title == title)
                .fetchOne(db)
            else { return false }
            object.title = newTitle
            try object.update(db)
            return true
        }
    }

    public func move(title: String, toPosition: Int) throws {
        try dbWriter.write { db in
            guard let categoryObject = try CategoryRecord
                .filter(CategoryRecord.Columns.title == title)
                .fetchOne(db)
            else { return }

            var categories = try CategoryRecord
                .order(CategoryRecord.Columns.isGroup.asc, CategoryRecord.Columns.sort.asc)
                .fetchAll(db)

            let fromPosition = categoryObject.sort
            guard
                fromPosition != toPosition,
                fromPosition >= 0, fromPosition < categories.count,
                toPosition >= 0, toPosition < categories.count
            else { return }

            let moved = categories.remove(at: fromPosition)
            categories.insert(moved, at: toPosition)

            for (index, var category) in categories.enumerated() where category.sort != index {
                category.sort = index
                try category.update(db)
            }
        }
    }

    public func addCategoriesToManga(sourceId: String, mangaId: String, categories: [String]) throws {
        try dbWriter.write { db in
            guard try LibraryMangaRecord
                .filter(
                    LibraryMangaRecord.Columns.sourceId == sourceId
                        && LibraryMangaRecord.Columns.mangaId == mangaId
                )
                .fetchCount(db) > 0
            else { return }

            for title in categories {
                guard let cat = try CategoryRecord
                    .filter(CategoryRecord.Columns.title == title)
                    .fetchOne(db),
                    let catId = cat.id
                else { continue }
                let exists = try LibraryCategoryRecord
                    .filter(
                        LibraryCategoryRecord.Columns.sourceId == sourceId
                            && LibraryCategoryRecord.Columns.mangaId == mangaId
                            && LibraryCategoryRecord.Columns.categoryId == catId
                    )
                    .fetchCount(db) > 0
                if !exists {
                    let link = LibraryCategoryRecord(sourceId: sourceId, mangaId: mangaId, categoryId: catId)
                    try link.insert(db)
                }
            }
        }
    }

    public func removeCategoriesFromManga(sourceId: String, mangaId: String, categories: [String]) throws {
        try dbWriter.write { db in
            for title in categories {
                guard let cat = try CategoryRecord
                    .filter(CategoryRecord.Columns.title == title)
                    .fetchOne(db),
                    let catId = cat.id
                else { continue }
                try LibraryCategoryRecord
                    .filter(
                        LibraryCategoryRecord.Columns.sourceId == sourceId
                            && LibraryCategoryRecord.Columns.mangaId == mangaId
                            && LibraryCategoryRecord.Columns.categoryId == catId
                    )
                    .deleteAll(db)
            }
        }
    }

    public func setMangaCategories(sourceId: String, mangaId: String, categories: [String]) throws {
        try dbWriter.write { db in
            guard try LibraryMangaRecord
                .filter(
                    LibraryMangaRecord.Columns.sourceId == sourceId
                        && LibraryMangaRecord.Columns.mangaId == mangaId
                )
                .fetchCount(db) > 0
            else { return }

            try LibraryCategoryRecord
                .filter(
                    LibraryCategoryRecord.Columns.sourceId == sourceId
                        && LibraryCategoryRecord.Columns.mangaId == mangaId
                )
                .deleteAll(db)

            for title in categories {
                guard let cat = try CategoryRecord
                    .filter(CategoryRecord.Columns.title == title)
                    .fetchOne(db),
                    let catId = cat.id
                else { continue }
                let link = LibraryCategoryRecord(sourceId: sourceId, mangaId: mangaId, categoryId: catId)
                try link.insert(db)
            }
        }
    }
}
