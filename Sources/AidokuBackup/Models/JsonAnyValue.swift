//
//  JsonAnyValue.swift
//  AidokuBackup
//
//  Wire-compatible polymorphic JSON value used for settings export.
//

import Foundation

public enum JsonAnyType: Int, Sendable {
    case null = 0
    case int = 1
    case string = 3
    case bool = 4
    case array = 5
    case object = 6
    case double = 7
    case intArray = 8
}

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
}

extension JsonAnyValue: Codable {
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()

        if let bool = try? container.decode(Bool.self) {
            type = .bool
            boolValue = bool
            intValue = nil
            doubleValue = nil
            stringValue = nil
            intArrayValue = nil
            stringArrayValue = nil
            objectValue = nil
        } else if let int = try? container.decode(Int.self) {
            type = .int
            boolValue = nil
            intValue = int
            doubleValue = Double(int)
            stringValue = nil
            intArrayValue = nil
            stringArrayValue = nil
            objectValue = nil
        } else if let float = try? container.decode(Float.self) {
            type = .double
            boolValue = nil
            intValue = Int(float)
            doubleValue = Double(float)
            stringValue = nil
            intArrayValue = nil
            stringArrayValue = nil
            objectValue = nil
        } else if let double = try? container.decode(Double.self) {
            type = .double
            boolValue = nil
            intValue = Int(double)
            doubleValue = double
            stringValue = nil
            intArrayValue = nil
            stringArrayValue = nil
            objectValue = nil
        } else if let string = try? container.decode(String.self) {
            type = .string
            boolValue = nil
            intValue = nil
            doubleValue = nil
            stringValue = string
            intArrayValue = nil
            stringArrayValue = nil
            objectValue = nil
        } else if let ints = try? container.decode([Int].self) {
            type = .intArray
            boolValue = nil
            intValue = nil
            doubleValue = nil
            stringValue = nil
            intArrayValue = ints
            stringArrayValue = nil
            objectValue = nil
        } else if let strings = try? container.decode([String].self) {
            type = .array
            boolValue = nil
            intValue = nil
            doubleValue = nil
            stringValue = nil
            intArrayValue = nil
            stringArrayValue = strings
            objectValue = nil
        } else if let object = try? container.decode([String: JsonAnyValue].self) {
            type = .object
            boolValue = nil
            intValue = nil
            doubleValue = nil
            stringValue = nil
            intArrayValue = nil
            stringArrayValue = nil
            objectValue = object
        } else {
            type = .null
            boolValue = nil
            intValue = nil
            doubleValue = nil
            stringValue = nil
            intArrayValue = nil
            stringArrayValue = nil
            objectValue = nil
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch type {
        case .null: break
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

public extension JsonAnyValue {
    static func null() -> JsonAnyValue {
        .init(type: .null)
    }

    static func string(_ value: String) -> JsonAnyValue {
        .init(type: .string, stringValue: value)
    }

    static func int(_ value: Int) -> JsonAnyValue {
        .init(type: .int, intValue: value, doubleValue: Double(value))
    }

    static func double(_ value: Double) -> JsonAnyValue {
        .init(type: .double, intValue: Int(value), doubleValue: value)
    }

    static func bool(_ value: Bool) -> JsonAnyValue {
        .init(type: .bool, boolValue: value)
    }

    static func array(_ value: [String]) -> JsonAnyValue {
        .init(type: .array, stringArrayValue: value)
    }

    static func intArray(_ value: [Int]) -> JsonAnyValue {
        .init(type: .intArray, intArrayValue: value)
    }

    static func object(_ value: [String: JsonAnyValue]) -> JsonAnyValue {
        .init(type: .object, objectValue: value)
    }

    /// Best-effort conversion from a heterogeneous value (e.g. UserDefaults / JSON object).
    /// Supports the same scalar/array set used by legacy settings export, plus nested objects.
    static func from(_ value: Any) -> JsonAnyValue? {
        // Order mirrors typical UserDefaults/JSON bridging: Bool before numeric so true/false
        // are not captured as 1/0 when bridged through NSNumber.
        switch value {
        case let value as String:
            return .string(value)
        case let value as Bool:
            return .bool(value)
        case let value as Int:
            return .int(value)
        case let value as Double:
            return .double(value)
        case let value as Float:
            return .double(Double(value))
        case let value as [String]:
            return .array(value)
        case let value as [Int]:
            return .intArray(value)
        case let value as [String: Any]:
            var object: [String: JsonAnyValue] = [:]
            for (key, nested) in value {
                if let converted = from(nested) {
                    object[key] = converted
                }
            }
            return .object(object)
        case let value as [Any]:
            // Homogeneous string or int arrays only (matches wire types).
            if let strings = value as? [String] {
                return .array(strings)
            }
            if let ints = value as? [Int] {
                return .intArray(ints)
            }
            return nil
        default:
            return nil
        }
    }
}
