//
//  ModelInfo.swift
//  AidokuUpscale
//
//  Portable catalog / on-disk metadata for CoreML upscale models.
//

import Foundation

/// Remote catalog payload: `{ "models": [ ... ] }`.
public struct ModelList: Codable, Sendable, Hashable {
    public var models: [ModelInfo]

    public init(models: [ModelInfo]) {
        self.models = models
    }
}

/// Description of a single upscale model (catalog entry or installed package).
public struct ModelInfo: Codable, Sendable, Hashable, Identifiable {
    public var id: String { file }

    public var name: String?
    public var info: String?
    public var tags: [String]?
    /// `"multiarray"` or `"image"` (Vision path).
    public var type: String?
    /// Minimum Apple OS major version (catalog filter).
    public var miniOS: Int?
    /// Engine configuration (`inputName`, `blockSize`, `scale`, …).
    public var config: [String: ModelConfigValue]?
    /// Remote path (catalog) or local file name (installed).
    public var file: String
    /// Approximate on-disk size in bytes when known.
    public var size: Int?

    public init(
        name: String? = nil,
        info: String? = nil,
        tags: [String]? = nil,
        type: String? = nil,
        miniOS: Int? = nil,
        config: [String: ModelConfigValue]? = nil,
        file: String,
        size: Int? = nil
    ) {
        self.name = name
        self.info = info
        self.tags = tags
        self.type = type
        self.miniOS = miniOS
        self.config = config
        self.file = file
        self.size = size
    }

    /// Flatten config into `[String: Any]` for engine constructors.
    public var rawConfig: [String: Any] {
        config?.compactMapValues { $0.toRaw() } ?? [:]
    }
}

/// JSON-friendly heterogenous value used in model `config` dictionaries.
public enum ModelConfigValue: Codable, Sendable, Hashable {
    case null
    case bool(Bool)
    case int(Int)
    case double(Double)
    case string(String)
    case intArray([Int])
    case stringArray([String])
    case object([String: ModelConfigValue])

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Int.self) {
            self = .int(value)
        } else if let value = try? container.decode(Double.self) {
            self = .double(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([Int].self) {
            self = .intArray(value)
        } else if let value = try? container.decode([String].self) {
            self = .stringArray(value)
        } else if let value = try? container.decode([String: ModelConfigValue].self) {
            self = .object(value)
        } else {
            self = .null
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null: try container.encodeNil()
        case .bool(let value): try container.encode(value)
        case .int(let value): try container.encode(value)
        case .double(let value): try container.encode(value)
        case .string(let value): try container.encode(value)
        case .intArray(let value): try container.encode(value)
        case .stringArray(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        }
    }

    public func toRaw() -> Any? {
        switch self {
        case .null: return nil
        case .bool(let value): return value
        case .int(let value): return value
        case .double(let value): return value
        case .string(let value): return value
        case .intArray(let value): return value
        case .stringArray(let value): return value
        case .object(let value): return value.compactMapValues { $0.toRaw() }
        }
    }
}
