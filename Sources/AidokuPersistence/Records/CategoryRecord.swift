//
//  CategoryRecord.swift
//  AidokuPersistence
//

import Foundation
import GRDB

public struct CategoryRecord: Codable, FetchableRecord, MutablePersistableRecord, Sendable, Hashable {
    public static let databaseTableName = "category"

    public var id: Int64?
    public var title: String
    public var sort: Int
    /// Named `isGroup` because `group` is an SQL keyword.
    public var isGroup: Bool
    public var data: Data?

    public init(
        id: Int64? = nil,
        title: String,
        sort: Int = 0,
        isGroup: Bool = false,
        data: Data? = nil
    ) {
        self.id = id
        self.title = title
        self.sort = sort
        self.isGroup = isGroup
        self.data = data
    }

    public enum Columns: String, ColumnExpression {
        case id, title, sort, isGroup, data
    }

    public mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

extension CategoryRecord {
    public func toDTO() -> CategoryDTO {
        CategoryDTO(
            id: id ?? 0,
            title: title,
            sort: sort,
            isGroup: isGroup,
            data: data
        )
    }

    public static func from(dto: CategoryDTO) -> CategoryRecord {
        CategoryRecord(
            id: dto.id == 0 ? nil : dto.id,
            title: dto.title,
            sort: dto.sort,
            isGroup: dto.isGroup,
            data: dto.data
        )
    }
}
