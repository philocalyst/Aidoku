//
//  LocalFileInfoRepository.swift
//  AidokuPersistence
//
//  Local file path metadata for local source manga/chapters.
//

import AidokuDomain
import Foundation
import GRDB

public struct LocalFileInfoRepository: Sendable {
    private let dbWriter: any DatabaseWriter

    public init(dbWriter: any DatabaseWriter) {
        self.dbWriter = dbWriter
    }

    public func clear() throws {
        try dbWriter.write { db in
            try LocalFileInfoRecord.deleteAll(db)
        }
    }

    public func getAll() throws -> [LocalFileInfoDTO] {
        try dbWriter.read { db in
            try LocalFileInfoRecord.fetchAll(db).map { $0.toDTO() }
        }
    }

    public func get(id: Int64) throws -> LocalFileInfoDTO? {
        try dbWriter.read { db in
            try LocalFileInfoRecord
                .filter(LocalFileInfoRecord.Columns.id == id)
                .fetchOne(db)?
                .toDTO()
        }
    }

    public func getForManga(sourceId: String, mangaId: String) throws -> LocalFileInfoDTO? {
        try dbWriter.read { db in
            try LocalFileInfoRecord
                .filter(
                    LocalFileInfoRecord.Columns.mangaSourceId == sourceId
                        && LocalFileInfoRecord.Columns.mangaId == mangaId
                )
                .fetchOne(db)?
                .toDTO()
        }
    }

    public func getForChapter(sourceId: String, mangaId: String, chapterId: String) throws -> LocalFileInfoDTO? {
        try dbWriter.read { db in
            try LocalFileInfoRecord
                .filter(
                    LocalFileInfoRecord.Columns.chapterSourceId == sourceId
                        && LocalFileInfoRecord.Columns.chapterMangaId == mangaId
                        && LocalFileInfoRecord.Columns.chapterId == chapterId
                )
                .fetchOne(db)?
                .toDTO()
        }
    }

    public func getByPath(_ path: String) throws -> LocalFileInfoDTO? {
        try dbWriter.read { db in
            try LocalFileInfoRecord
                .filter(LocalFileInfoRecord.Columns.path == path)
                .fetchOne(db)?
                .toDTO()
        }
    }

    @discardableResult
    public func create(_ dto: LocalFileInfoDTO) throws -> LocalFileInfoDTO {
        try dbWriter.write { db in
            var record = LocalFileInfoRecord.from(dto: dto)
            try record.insert(db)
            return record.toDTO()
        }
    }

    @discardableResult
    public func createForManga(
        path: String,
        mangaId: MangaID,
        dateCreated: Date? = nil,
        dateModified: Date? = nil
    ) throws -> LocalFileInfoDTO {
        try create(LocalFileInfoDTO(
            path: path,
            dateCreated: dateCreated,
            dateModified: dateModified,
            mangaId: mangaId
        ))
    }

    @discardableResult
    public func createForChapter(
        path: String,
        chapterId: ChapterID,
        dateCreated: Date? = nil,
        dateModified: Date? = nil
    ) throws -> LocalFileInfoDTO {
        try create(LocalFileInfoDTO(
            path: path,
            dateCreated: dateCreated,
            dateModified: dateModified,
            chapterId: chapterId
        ))
    }

    public func update(_ dto: LocalFileInfoDTO) throws {
        try dbWriter.write { db in
            var record = LocalFileInfoRecord.from(dto: dto)
            try record.update(db)
        }
    }

    public func remove(id: Int64) throws {
        try dbWriter.write { db in
            try LocalFileInfoRecord
                .filter(LocalFileInfoRecord.Columns.id == id)
                .deleteAll(db)
        }
    }

    public func removeForManga(sourceId: String, mangaId: String) throws {
        try dbWriter.write { db in
            try LocalFileInfoRecord
                .filter(
                    LocalFileInfoRecord.Columns.mangaSourceId == sourceId
                        && LocalFileInfoRecord.Columns.mangaId == mangaId
                )
                .deleteAll(db)
        }
    }

    public func removeForChapter(sourceId: String, mangaId: String, chapterId: String) throws {
        try dbWriter.write { db in
            try LocalFileInfoRecord
                .filter(
                    LocalFileInfoRecord.Columns.chapterSourceId == sourceId
                        && LocalFileInfoRecord.Columns.chapterMangaId == mangaId
                        && LocalFileInfoRecord.Columns.chapterId == chapterId
                )
                .deleteAll(db)
        }
    }
}
