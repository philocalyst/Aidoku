//
//  MangaRepository.swift
//  AidokuPersistence
//
//  Parity with CoreDataManager+Manga.
//

import AidokuDomain
import Foundation
import GRDB

public struct MangaRepository: Sendable {
    private let dbWriter: any DatabaseWriter

    public init(dbWriter: any DatabaseWriter) {
        self.dbWriter = dbWriter
    }

    // MARK: - Clear / list

    public func clear() throws {
        try dbWriter.write { db in
            try MangaRecord.deleteAll(db)
        }
    }

    public func getAll() throws -> [MangaRecordDTO] {
        try dbWriter.read { db in
            try MangaRecord.fetchAll(db).map { $0.toDTO() }
        }
    }

    public func get(sourceId: String, mangaId: String) throws -> MangaRecordDTO? {
        try dbWriter.read { db in
            try fetch(db: db, sourceId: sourceId, mangaId: mangaId)?.toDTO()
        }
    }

    public func get(id: MangaID) throws -> MangaRecordDTO? {
        try get(sourceId: id.sourceID.rawValue, mangaId: id.mangaKey)
    }

    public func has(sourceId: String, mangaId: String) throws -> Bool {
        try dbWriter.read { db in
            try MangaRecord
                .filter(MangaRecord.Columns.sourceId == sourceId && MangaRecord.Columns.id == mangaId)
                .fetchCount(db) > 0
        }
    }

    // MARK: - Create / upsert

    @discardableResult
    public func create(_ dto: MangaRecordDTO) throws -> MangaRecordDTO {
        try dbWriter.write { db in
            var record = MangaRecord.from(dto: dto)
            try record.insert(db)
            return record.toDTO()
        }
    }

    @discardableResult
    public func create(domain: MangaDTO, extras: MangaPersistenceExtras = .init()) throws -> MangaRecordDTO {
        try create(MangaRecord.from(domain: domain, extras: extras).toDTO())
    }

    @discardableResult
    public func getOrCreate(_ dto: MangaRecordDTO) throws -> MangaRecordDTO {
        try dbWriter.write { db in
            if let existing = try fetch(db: db, sourceId: dto.id.sourceID.rawValue, mangaId: dto.id.mangaKey) {
                return existing.toDTO()
            }
            var record = MangaRecord.from(dto: dto)
            try record.insert(db)
            return record.toDTO()
        }
    }

    /// Removes manga unless it has local file info (then only removes library entry).
    public func remove(sourceId: String, mangaId: String) throws {
        try dbWriter.write { db in
            let hasFile = try LocalFileInfoRecord
                .filter(
                    LocalFileInfoRecord.Columns.mangaSourceId == sourceId
                        && LocalFileInfoRecord.Columns.mangaId == mangaId
                )
                .fetchCount(db) > 0
            if hasFile {
                try LibraryMangaRecord
                    .filter(
                        LibraryMangaRecord.Columns.sourceId == sourceId
                            && LibraryMangaRecord.Columns.mangaId == mangaId
                    )
                    .deleteAll(db)
            } else {
                try MangaRecord
                    .filter(MangaRecord.Columns.sourceId == sourceId && MangaRecord.Columns.id == mangaId)
                    .deleteAll(db)
            }
        }
    }

    public func remove(id: MangaID) throws {
        try remove(sourceId: id.sourceID.rawValue, mangaId: id.mangaKey)
    }

    // MARK: - Cover / edited keys

    /// Sets cover URL. When `original` is true, clears the cover edited flag; otherwise sets it.
    /// - Returns: Previous cover URL.
    @discardableResult
    public func setCover(
        sourceId: String,
        mangaId: String,
        coverUrl: String?,
        original: Bool = false
    ) throws -> String? {
        try dbWriter.write { db in
            guard var record = try fetch(db: db, sourceId: sourceId, mangaId: mangaId) else {
                return nil
            }
            let previous = record.cover
            record.cover = coverUrl
            var keys = EditedKeys(rawValue: record.editedKeys)
            if original {
                keys.remove(.cover)
            } else {
                keys.insert(.cover)
            }
            record.editedKeys = keys.rawValue
            try record.update(db)
            return previous
        }
    }

    public func hasEditedKey(sourceId: String, mangaId: String, key: EditedKeys) throws -> Bool {
        try dbWriter.read { db in
            guard let record = try fetch(db: db, sourceId: sourceId, mangaId: mangaId) else {
                return false
            }
            return EditedKeys(rawValue: record.editedKeys).contains(key)
        }
    }

    /// Updates manga details respecting edited keys unless `override` is true.
    @discardableResult
    public func updateDetails(_ dto: MangaRecordDTO, override: Bool = false) throws -> MangaRecordDTO? {
        try dbWriter.write { db in
            guard var record = try fetch(
                db: db,
                sourceId: dto.id.sourceID.rawValue,
                mangaId: dto.id.mangaKey
            ) else {
                return nil
            }
            record.apply(dto: dto, override: override)
            try record.update(db)
            return record.toDTO()
        }
    }

    public func getViewerRaw(sourceId: String, mangaId: String) throws -> Int {
        try dbWriter.read { db in
            try fetch(db: db, sourceId: sourceId, mangaId: mangaId)?.viewer ?? -1
        }
    }

    public func getChapterFilters(sourceId: String, mangaId: String) throws -> ChapterFilters {
        try dbWriter.read { db in
            guard let record = try fetch(db: db, sourceId: sourceId, mangaId: mangaId) else {
                return ChapterFilters()
            }
            let scanlators = record.scanlatorFilterArray
            return ChapterFilters(
                flags: record.chapterFlags,
                language: record.langFilter,
                scanlators: scanlators.isEmpty ? nil : scanlators
            )
        }
    }

    public func setChapterFilters(
        sourceId: String,
        mangaId: String,
        flags: Int? = nil,
        language: String? = nil,
        scanlators: [String]? = nil
    ) throws {
        try dbWriter.write { db in
            guard var record = try fetch(db: db, sourceId: sourceId, mangaId: mangaId) else { return }
            if let flags { record.chapterFlags = flags }
            if language != nil { record.langFilter = language }
            if let scanlators { record.scanlatorFilterArray = scanlators }
            try record.update(db)
        }
    }

    // MARK: - Internal

    func fetch(db: Database, sourceId: String, mangaId: String) throws -> MangaRecord? {
        try MangaRecord
            .filter(MangaRecord.Columns.sourceId == sourceId && MangaRecord.Columns.id == mangaId)
            .fetchOne(db)
    }
}
