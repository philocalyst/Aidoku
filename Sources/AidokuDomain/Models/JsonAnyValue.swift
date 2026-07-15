//
//  JsonAnyValue.swift
//  AidokuDomain
//

import Foundation

/// Discriminator for heterogeneous JSON values.
public enum JsonAnyType: Int, Codable, Sendable, Hashable {
    case null = 0
    case int = 1
    case string = 3
    case bool = 4
    case array = 5
    case object = 6
    case double = 7
    case intArray = 8
}

/// Heterogeneous JSON value used in backups and setting defaults.
public struct JsonAnyValue: Hashable, Sendable {
    public let type: JsonAnyType

    public var boolValue: Bool?
    public var intValue: Int?
    public var doubleValue: Double?
    public var stringValue: String?
    public var intArrayValue: [Int]?
    public var stringArrayValue: [String]?
    public var objectValue: [String: JsonAnyValue]?

    public init(
        type: JsonAnyType,
        boolValue: Bool? = nil,
        intValue: Int? = nil,
        doubleValue: Double? = nil,
        stringValue: String? = nil,
        intArrayValue: [Int]? = nil,
        stringArrayValue: [String]? = nil,
        objectValue: [String: JsonAnyValue]? = nil
    ) {
        self.type = type
        self.boolValue = boolValue
        self.intValue = intValue
        self.doubleValue = doubleValue
        self.stringValue = stringValue
        self.intArrayValue = intArrayValue
        self.stringArrayValue = stringArrayValue
        self.objectValue = objectValue
    }

    public func toRaw() -> Any? {
        switch type {
        case .null: return nil
        case .int: return intValue
        case .string: return stringValue
        case .bool: return boolValue
        case .array: return stringArrayValue
        case .object: return objectValue?.mapValues { $0.toRaw() }
        case .double: return doubleValue
        case .intArray: return intArrayValue
        }
    }

    public static func null() -> JsonAnyValue { .init(type: .null) }
    public static func string(_ value: String) -> JsonAnyValue { .init(type: .string, stringValue: value) }
    public static func int(_ value: Int) -> JsonAnyValue { .init(type: .int, intValue: value, doubleValue: Double(value)) }
    public static func double(_ value: Double) -> JsonAnyValue { .init(type: .double, intValue: Int(value), doubleValue: value) }
    public static func bool(_ value: Bool) -> JsonAnyValue { .init(type: .bool, boolValue: value) }
    public static func array(_ value: [String]) -> JsonAnyValue { .init(type: .array, stringArrayValue: value) }
    public static func intArray(_ value: [Int]) -> JsonAnyValue { .init(type: .intArray, intArrayValue: value) }
    public static func object(_ value: [String: JsonAnyValue]) -> JsonAnyValue { .init(type: .object, objectValue: value) }
}

extension JsonAnyValue: Codable {
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()

        if container.decodeNil() {
            self = .null()
        } else if let bool = try? container.decode(Bool.self) {
            self = .bool(bool)
        } else if let int = try? container.decode(Int.self) {
            self = .int(int)
        } else if let double = try? container.decode(Double.self) {
            // Prefer int when the value is integral and fits.
            if double.rounded() == double, double >= Double(Int.min), double <= Double(Int.max) {
                self = .int(Int(double))
            } else {
                self = .double(double)
            }
        } else if let string = try? container.decode(String.self) {
            self = .string(string)
        } else if let ints = try? container.decode([Int].self) {
            self = .intArray(ints)
        } else if let strings = try? container.decode([String].self) {
            self = .array(strings)
        } else if let object = try? container.decode([String: JsonAnyValue].self) {
            self = .object(object)
        } else {
            self = .null()
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch type {
        case .null: try container.encodeNil()
        case .int: try container.encode(intValue)
        case .string: try container.encode(stringValue)
        case .bool: try container.encode(boolValue)
        case .array: try container.encode(stringArrayValue)
        case .object: try container.encode(objectValue)
        case .double: try container.encode(doubleValue)
        case .intArray: try container.encode(intArrayValue)
        }
    }
}
