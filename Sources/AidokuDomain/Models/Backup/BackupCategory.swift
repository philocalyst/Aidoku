//
//  BackupCategory.swift
//  AidokuDomain
//

import Foundation

/// Category backup entry — decodes either a plain string title or a full object.
public struct BackupCategory: Hashable, Sendable {
    public var title: String?
    public var sort: Int?
    public var group: Bool?
    public var data: Data?

    public init(title: String? = nil, sort: Int? = nil, group: Bool? = nil, data: Data? = nil) {
        self.title = title
        self.sort = sort
        self.group = group
        self.data = data
    }

    public func toCategory() -> Category {
        Category(
            title: title ?? "",
            sort: sort ?? 0,
            isGroup: group ?? false,
            data: data
        )
    }

    public init(from category: Category) {
        self.init(
            title: category.title,
            sort: category.sort,
            group: category.isGroup ? true : nil,
            data: category.data
        )
    }
}

extension BackupCategory: Codable {
    public init(from decoder: Decoder) throws {
        // try decoding just as a string
        let container = try decoder.singleValueContainer()
        if let title = try? container.decode(String.self) {
            self.title = title
            self.sort = nil
            self.group = nil
            self.data = nil
            return
        }
        let objectContainer = try decoder.container(keyedBy: CodingKeys.self)
        self.title = try objectContainer.decodeIfPresent(String.self, forKey: .title)
        self.sort = try objectContainer.decodeIfPresent(Int.self, forKey: .sort)
        self.group = try objectContainer.decodeIfPresent(Bool.self, forKey: .group)
        self.data = try objectContainer.decodeIfPresent(Data.self, forKey: .data)
    }

    public func encode(to encoder: Encoder) throws {
        if sort == nil, group == nil, data == nil, let title {
            var container = encoder.singleValueContainer()
            try container.encode(title)
        } else {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encodeIfPresent(title, forKey: .title)
            try container.encodeIfPresent(sort, forKey: .sort)
            try container.encodeIfPresent(group, forKey: .group)
            try container.encodeIfPresent(data, forKey: .data)
        }
    }

    private enum CodingKeys: String, CodingKey {
        case title, sort, group, data
    }
}
