//
//  SourceRecord.swift
//  AidokuPersistence
//

import AidokuDomain
import Foundation
import GRDB

public struct SourceRecord: Codable, FetchableRecord, MutablePersistableRecord, Sendable, Hashable {
    public static let databaseTableName = "source"

    public var id: String
    public var apiVersion: String
    public var path: String?
    public var listing: Int
    public var customSource: Data?

    public init(
        id: String,
        apiVersion: String = "0.6",
        path: String? = nil,
        listing: Int = 0,
        customSource: Data? = nil
    ) {
        self.id = id
        self.apiVersion = apiVersion
        self.path = path
        self.listing = listing
        self.customSource = customSource
    }

    public enum Columns: String, ColumnExpression {
        case id, apiVersion, path, listing, customSource
    }
}

extension SourceRecord {
    public func toDTO() -> SourceDTO {
        SourceDTO(
            id: SourceID(id),
            apiVersion: apiVersion,
            path: path,
            listing: listing,
            customSource: customSource
        )
    }

    public static func from(dto: SourceDTO) -> SourceRecord {
        SourceRecord(
            id: dto.id.rawValue,
            apiVersion: dto.apiVersion,
            path: dto.path,
            listing: dto.listing,
            customSource: dto.customSource
        )
    }
}
