//
//  SourceRepository.swift
//  AidokuPersistence
//
//  Parity with CoreDataManager+Source.
//

import AidokuDomain
import Foundation
import GRDB

public struct SourceRepository: Sendable {
    private let dbWriter: any DatabaseWriter

    public init(dbWriter: any DatabaseWriter) {
        self.dbWriter = dbWriter
    }

    public func clear() throws {
        try dbWriter.write { db in
            try SourceRecord.deleteAll(db)
        }
    }

    public func getAll() throws -> [SourceDTO] {
        try dbWriter.read { db in
            try SourceRecord.fetchAll(db).map { $0.toDTO() }
        }
    }

    public func has(id: String) throws -> Bool {
        try dbWriter.read { db in
            try SourceRecord
                .filter(SourceRecord.Columns.id == id)
                .fetchCount(db) > 0
        }
    }

    public func get(id: String) throws -> SourceDTO? {
        try dbWriter.read { db in
            try SourceRecord
                .filter(SourceRecord.Columns.id == id)
                .fetchOne(db)?
                .toDTO()
        }
    }

    @discardableResult
    public func create(_ dto: SourceDTO) throws -> SourceDTO {
        try dbWriter.write { db in
            var record = SourceRecord.from(dto: dto)
            try record.save(db) // insert or update by primary key
            return record.toDTO()
        }
    }

    @discardableResult
    public func create(
        id: String,
        apiVersion: String = "0.6",
        path: String? = nil,
        listing: Int = 0,
        customSource: Data? = nil
    ) throws -> SourceDTO {
        try create(SourceDTO(
            id: SourceID(id),
            apiVersion: apiVersion,
            path: path,
            listing: listing,
            customSource: customSource
        ))
    }

    public func remove(id: String) throws {
        try dbWriter.write { db in
            try SourceRecord
                .filter(SourceRecord.Columns.id == id)
                .deleteAll(db)
        }
    }

    public func setListing(sourceId: String, listing: Int) throws {
        guard listing >= 0, listing < Int(Int16.max) else { return }
        try dbWriter.write { db in
            guard var source = try SourceRecord
                .filter(SourceRecord.Columns.id == sourceId)
                .fetchOne(db)
            else { return }
            source.listing = listing
            try source.update(db)
        }
    }

    public func getListing(sourceId: String) throws -> Int? {
        try dbWriter.read { db in
            try SourceRecord
                .filter(SourceRecord.Columns.id == sourceId)
                .fetchOne(db)?
                .listing
        }
    }
}
