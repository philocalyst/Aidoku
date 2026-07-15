//
//  BackupCategory.swift
//  AidokuBackup
//
//  Supports legacy string-only categories and the modern object form.
//

import Foundation

public struct BackupCategory: Hashable, Sendable {
    public let title: String?
    public let sort: Int?
    public let group: Bool?
    public let data: Data?

    public init(title: String?, sort: Int? = nil, group: Bool? = nil, data: Data? = nil) {
        self.title = title
        self.sort = sort
        self.group = group
        self.data = data
    }

    private enum CodingKeys: String, CodingKey {
        case title
        case sort
        case group
        case data
    }
}

extension BackupCategory: Decodable {
    public init(from decoder: any Decoder) throws {
        // try decoding just as a string (legacy)
        let container = try decoder.singleValueContainer()
        if let title = try? container.decode(String.self) {
            self.title = title
            self.sort = nil
            self.group = nil
            self.data = nil
            return
        }
        // otherwise, assume object
        let objectContainer = try decoder.container(keyedBy: CodingKeys.self)
        self.title = try? objectContainer.decodeIfPresent(String.self, forKey: .title)
        self.sort = try? objectContainer.decodeIfPresent(Int.self, forKey: .sort)
        self.group = try? objectContainer.decodeIfPresent(Bool.self, forKey: .group)
        self.data = try? objectContainer.decodeIfPresent(Data.self, forKey: .data)
    }
}

extension BackupCategory: Encodable {
    public func encode(to encoder: any Encoder) throws {
        // Always encode the modern object form when writing.
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(title, forKey: .title)
        try container.encodeIfPresent(sort, forKey: .sort)
        try container.encodeIfPresent(group, forKey: .group)
        try container.encodeIfPresent(data, forKey: .data)
    }
}
