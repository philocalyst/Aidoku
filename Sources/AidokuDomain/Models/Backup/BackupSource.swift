//
//  BackupSource.swift
//  AidokuDomain
//

import Foundation

/// Source backup entry — decodes either a plain string id or a full object.
public struct BackupSource: Hashable, Sendable {
    public var id: String
    public var apiVersion: String?
    public var config: Data?

    public init(id: String, apiVersion: String? = nil, config: Data? = nil) {
        self.id = id
        self.apiVersion = apiVersion
        self.config = config
    }

    public var sourceID: SourceID { SourceID(id) }

    public var customSourceConfig: CustomSourceConfig? {
        guard let config else { return nil }
        return try? CustomSourceConfig(from: config)
    }
}

extension BackupSource: Codable {
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let id = try? container.decode(String.self) {
            self.id = id
            self.apiVersion = nil
            self.config = nil
            return
        }
        let objectContainer = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try objectContainer.decode(String.self, forKey: .id)
        self.apiVersion = try objectContainer.decodeIfPresent(String.self, forKey: .apiVersion)
        self.config = try objectContainer.decodeIfPresent(Data.self, forKey: .config)
    }

    public func encode(to encoder: Encoder) throws {
        if let config {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(id, forKey: .id)
            try container.encode(apiVersion, forKey: .apiVersion)
            try container.encode(config, forKey: .config)
        } else {
            var container = encoder.singleValueContainer()
            try container.encode(id)
        }
    }

    private enum CodingKeys: String, CodingKey {
        case id, apiVersion, config
    }
}
