//
//  LocalFileInfoRecord.swift
//  AidokuPersistence
//

import AidokuDomain
import Foundation
import GRDB

public struct LocalFileInfoRecord: Codable, FetchableRecord, MutablePersistableRecord, Sendable, Hashable {
    public static let databaseTableName = "localFileInfo"

    public var id: Int64?
    public var path: String
    public var dateCreated: Date?
    public var dateModified: Date?

    public var mangaSourceId: String?
    public var mangaId: String?

    public var chapterSourceId: String?
    public var chapterMangaId: String?
    public var chapterId: String?

    public init(
        id: Int64? = nil,
        path: String,
        dateCreated: Date? = nil,
        dateModified: Date? = nil,
        mangaSourceId: String? = nil,
        mangaId: String? = nil,
        chapterSourceId: String? = nil,
        chapterMangaId: String? = nil,
        chapterId: String? = nil
    ) {
        self.id = id
        self.path = path
        self.dateCreated = dateCreated
        self.dateModified = dateModified
        self.mangaSourceId = mangaSourceId
        self.mangaId = mangaId
        self.chapterSourceId = chapterSourceId
        self.chapterMangaId = chapterMangaId
        self.chapterId = chapterId
    }

    public enum Columns: String, ColumnExpression {
        case id, path, dateCreated, dateModified
        case mangaSourceId, mangaId
        case chapterSourceId, chapterMangaId, chapterId
    }

    public mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

extension LocalFileInfoRecord {
    public var linkedMangaID: MangaID? {
        guard let mangaSourceId, let mangaId else { return nil }
        return MangaID(sourceKey: mangaSourceId, mangaKey: mangaId)
    }

    public var linkedChapterID: ChapterID? {
        guard let chapterSourceId, let chapterMangaId, let chapterId else { return nil }
        return ChapterID(sourceKey: chapterSourceId, mangaKey: chapterMangaId, chapterKey: chapterId)
    }

    public func toDTO() -> LocalFileInfoDTO {
        LocalFileInfoDTO(
            id: id ?? 0,
            path: path,
            dateCreated: dateCreated,
            dateModified: dateModified,
            mangaId: linkedMangaID,
            chapterId: linkedChapterID
        )
    }

    public static func from(dto: LocalFileInfoDTO) -> LocalFileInfoRecord {
        LocalFileInfoRecord(
            id: dto.id == 0 ? nil : dto.id,
            path: dto.path,
            dateCreated: dto.dateCreated,
            dateModified: dto.dateModified,
            mangaSourceId: dto.mangaId?.sourceID.rawValue,
            mangaId: dto.mangaId?.mangaKey,
            chapterSourceId: dto.chapterId?.sourceID.rawValue,
            chapterMangaId: dto.chapterId?.mangaKey,
            chapterId: dto.chapterId?.chapterKey
        )
    }
}
