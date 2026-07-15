//
//  TrackRepository.swift
//  AidokuPersistence
//
//  Parity with CoreDataManager+Track.
//

import AidokuDomain
import Foundation
import GRDB

public struct TrackRepository: Sendable {
    private let dbWriter: any DatabaseWriter

    public init(dbWriter: any DatabaseWriter) {
        self.dbWriter = dbWriter
    }

    public func clear() throws {
        try dbWriter.write { db in
            try TrackRecord.deleteAll(db)
        }
    }

    public func getAll() throws -> [TrackDTO] {
        try dbWriter.read { db in
            try TrackRecord.fetchAll(db).map { $0.toDTO() }
        }
    }

    public func has(sourceId: String, mangaId: String) throws -> Bool {
        try dbWriter.read { db in
            try TrackRecord
                .filter(
                    TrackRecord.Columns.sourceId == sourceId
                        && TrackRecord.Columns.mangaId == mangaId
                )
                .fetchCount(db) > 0
        }
    }

    public func has(trackerId: String, sourceId: String, mangaId: String) throws -> Bool {
        try dbWriter.read { db in
            try TrackRecord
                .filter(
                    TrackRecord.Columns.trackerId == trackerId
                        && TrackRecord.Columns.sourceId == sourceId
                        && TrackRecord.Columns.mangaId == mangaId
                )
                .fetchCount(db) > 0
        }
    }

    public func get(trackerId: String, sourceId: String, mangaId: String) throws -> TrackDTO? {
        try dbWriter.read { db in
            try TrackRecord
                .filter(
                    TrackRecord.Columns.trackerId == trackerId
                        && TrackRecord.Columns.sourceId == sourceId
                        && TrackRecord.Columns.mangaId == mangaId
                )
                .fetchOne(db)?
                .toDTO()
        }
    }

    public func get(sourceId: String, mangaId: String) throws -> [TrackDTO] {
        try dbWriter.read { db in
            try TrackRecord
                .filter(
                    TrackRecord.Columns.sourceId == sourceId
                        && TrackRecord.Columns.mangaId == mangaId
                )
                .fetchAll(db)
                .map { $0.toDTO() }
        }
    }

    public func get(trackerId: String) throws -> [TrackDTO] {
        try dbWriter.read { db in
            try TrackRecord
                .filter(TrackRecord.Columns.trackerId == trackerId)
                .fetchAll(db)
                .map { $0.toDTO() }
        }
    }

    @discardableResult
    public func create(
        id: String,
        trackerId: String,
        sourceId: String,
        mangaId: String,
        title: String?,
        chapterOffset: Int = 0
    ) throws -> TrackDTO {
        try dbWriter.write { db in
            var record = TrackRecord(
                id: id,
                trackerId: trackerId,
                sourceId: sourceId,
                mangaId: mangaId,
                title: title,
                chapterOffset: chapterOffset
            )
            try record.insert(db)
            return record.toDTO()
        }
    }

    public func setChapterOffset(
        trackerId: String,
        sourceId: String,
        mangaId: String,
        chapterOffset: Int
    ) throws {
        try dbWriter.write { db in
            guard var record = try TrackRecord
                .filter(
                    TrackRecord.Columns.trackerId == trackerId
                        && TrackRecord.Columns.sourceId == sourceId
                        && TrackRecord.Columns.mangaId == mangaId
                )
                .fetchOne(db)
            else { return }
            record.chapterOffset = chapterOffset
            try record.update(db)
        }
    }

    public func remove(trackerId: String, sourceId: String, mangaId: String) throws {
        try dbWriter.write { db in
            try TrackRecord
                .filter(
                    TrackRecord.Columns.trackerId == trackerId
                        && TrackRecord.Columns.sourceId == sourceId
                        && TrackRecord.Columns.mangaId == mangaId
                )
                .deleteAll(db)
        }
    }

    public func removeAll(trackerId: String) throws {
        try dbWriter.write { db in
            try TrackRecord
                .filter(TrackRecord.Columns.trackerId == trackerId)
                .deleteAll(db)
        }
    }
}
