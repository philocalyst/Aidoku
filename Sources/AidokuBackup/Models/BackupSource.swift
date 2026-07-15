//
//  BackupSource.swift
//  AidokuBackup
//
//  Supports legacy string-only sources and the modern object form with config.
//

import Foundation

public struct BackupSource: Hashable, Sendable {
    public let id: String
    public let apiVersion: String?
    public let config: Data?

    public init(id: String, apiVersion: String? = nil, config: Data? = nil) {
        self.id = id
        self.apiVersion = apiVersion
        self.config = config
    }
}

extension BackupSource: Codable {
    public init(from decoder: any Decoder) throws {
        // try decoding just as a string
        let container = try decoder.singleValueContainer()
        if let id = try? container.decode(String.self) {
            self.id = id
            self.apiVersion = nil
            self.config = nil
            return
        }
        // otherwise, assume object
        let objectContainer = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try objectContainer.decode(String.self, forKey: .id)
        self.apiVersion = try? objectContainer.decodeIfPresent(String.self, forKey: .apiVersion)
        self.config = try? objectContainer.decodeIfPresent(Data.self, forKey: .config)
    }

    public func encode(to encoder: any Encoder) throws {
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
        case id
        case apiVersion
        case config
    }
}
