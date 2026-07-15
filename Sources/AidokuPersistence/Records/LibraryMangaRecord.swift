//
//  LibraryMangaRecord.swift
//  AidokuPersistence
//

import AidokuDomain
import Foundation
import GRDB

public struct LibraryMangaRecord: Codable, FetchableRecord, MutablePersistableRecord, Sendable, Hashable {
    public static let databaseTableName = "libraryManga"

    public var sourceId: String
    public var mangaId: String
    public var dateAdded: Date
    public var lastOpened: Date
    public var lastUpdated: Date
    public var lastUpdatedChapters: Date
    public var lastChapter: Date?
    public var lastRead: Date?

    public init(
        sourceId: String,
        mangaId: String,
        dateAdded: Date = .now,
        lastOpened: Date = .now,
        lastUpdated: Date = .now,
        lastUpdatedChapters: Date = .now,
        lastChapter: Date? = nil,
        lastRead: Date? = nil
    ) {
        self.sourceId = sourceId
        self.mangaId = mangaId
        self.dateAdded = dateAdded
        self.lastOpened = lastOpened
        self.lastUpdated = lastUpdated
        self.lastUpdatedChapters = lastUpdatedChapters
        self.lastChapter = lastChapter
        self.lastRead = lastRead
    }

    public enum Columns: String, ColumnExpression {
        case sourceId, mangaId, dateAdded, lastOpened, lastUpdated
        case lastUpdatedChapters, lastChapter, lastRead
    }
}

extension LibraryMangaRecord {
    public var mangaID: MangaID {
        MangaID(sourceKey: sourceId, mangaKey: mangaId)
    }

    public func toDTO(categoryTitles: [String] = []) -> LibraryMangaDTO {
        LibraryMangaDTO(
            id: mangaID,
            dateAdded: dateAdded,
            lastOpened: lastOpened,
            lastRead: lastRead,
            lastUpdated: lastUpdated,
            lastUpdatedChapters: lastUpdatedChapters,
            lastChapter: lastChapter,
            categoryTitles: categoryTitles
        )
    }

    public static func from(dto: LibraryMangaDTO) -> LibraryMangaRecord {
        LibraryMangaRecord(
            sourceId: dto.id.sourceID.rawValue,
            mangaId: dto.id.mangaKey,
            dateAdded: dto.dateAdded,
            lastOpened: dto.lastOpened,
            lastUpdated: dto.lastUpdated,
            lastUpdatedChapters: dto.lastUpdatedChapters,
            lastChapter: dto.lastChapter,
            lastRead: dto.lastRead
        )
    }
}

/// Junction row linking library manga to categories.
public struct LibraryCategoryRecord: Codable, FetchableRecord, PersistableRecord, Sendable, Hashable {
    public static let databaseTableName = "libraryCategory"

    public var sourceId: String
    public var mangaId: String
    public var categoryId: Int64

    public init(sourceId: String, mangaId: String, categoryId: Int64) {
        self.sourceId = sourceId
        self.mangaId = mangaId
        self.categoryId = categoryId
    }

    public enum Columns: String, ColumnExpression {
        case sourceId, mangaId, categoryId
    }
}
