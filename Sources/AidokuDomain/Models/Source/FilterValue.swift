//
//  FilterValue.swift
//  AidokuDomain
//

import Foundation

/// Enabled filter value for source search (wire-compatible with AidokuRunner).
public enum FilterValue: Hashable, Codable, Sendable {
    case text(id: String, value: String)
    case sort(SortFilterValue)
    case check(id: String, value: Int)
    case select(id: String, value: String)
    case multiselect(id: String, included: [String], excluded: [String])
    case range(id: String, from: Float?, to: Float?)

    public var id: String {
        switch self {
        case let .text(id, _): id
        case let .sort(value): value.id
        case let .check(id, _): id
        case let .select(id, _): id
        case let .multiselect(id, _, _): id
        case let .range(id, _, _): id
        }
    }

    private enum FilterType: UInt8 {
        case text = 0
        case sort = 1
        case check = 2
        case select = 3
        case multiselect = 4
        case range = 5
    }

    private enum CodingKeys: String, CodingKey {
        case id, type, index, value, ascending, included, excluded, from, to
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        guard let type = FilterType(rawValue: try container.decode(UInt8.self, forKey: .type)) else {
            throw DecodingError.dataCorruptedError(forKey: .type, in: container, debugDescription: "Invalid filter type")
        }
        switch type {
        case .text:
            self = .text(
                id: try container.decode(String.self, forKey: .id),
                value: try container.decode(String.self, forKey: .value)
            )
        case .sort:
            let id = try container.decode(String.self, forKey: .id)
            let index = try container.decode(Int32.self, forKey: .index)
            let ascending = try container.decode(Bool.self, forKey: .ascending)
            self = .sort(SortFilterValue(id: id, index: Int(index), ascending: ascending))
        case .check:
            self = .check(
                id: try container.decode(String.self, forKey: .id),
                value: try container.decode(Int.self, forKey: .value)
            )
        case .select:
            self = .select(
                id: try container.decode(String.self, forKey: .id),
                value: try container.decode(String.self, forKey: .value)
            )
        case .multiselect:
            self = .multiselect(
                id: try container.decode(String.self, forKey: .id),
                included: try container.decode([String].self, forKey: .included),
                excluded: try container.decode([String].self, forKey: .excluded)
            )
        case .range:
            self = .range(
                id: try container.decode(String.self, forKey: .id),
                from: try container.decodeIfPresent(Float.self, forKey: .from),
                to: try container.decodeIfPresent(Float.self, forKey: .to)
            )
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case let .text(id, value):
            try container.encode(FilterType.text.rawValue, forKey: .type)
            try container.encode(id, forKey: .id)
            try container.encode(value, forKey: .value)
        case let .sort(value):
            try container.encode(FilterType.sort.rawValue, forKey: .type)
            try container.encode(value.id, forKey: .id)
            try container.encode(value.index, forKey: .index)
            try container.encode(value.ascending, forKey: .ascending)
        case let .check(id, value):
            try container.encode(FilterType.check.rawValue, forKey: .type)
            try container.encode(id, forKey: .id)
            try container.encode(value, forKey: .value)
        case let .select(id, value):
            try container.encode(FilterType.select.rawValue, forKey: .type)
            try container.encode(id, forKey: .id)
            try container.encode(value, forKey: .value)
        case let .multiselect(id, included, excluded):
            try container.encode(FilterType.multiselect.rawValue, forKey: .type)
            try container.encode(id, forKey: .id)
            try container.encode(included, forKey: .included)
            try container.encode(excluded, forKey: .excluded)
        case let .range(id, from, to):
            try container.encode(FilterType.range.rawValue, forKey: .type)
            try container.encode(id, forKey: .id)
            try container.encodeIfPresent(from, forKey: .from)
            try container.encodeIfPresent(to, forKey: .to)
        }
    }
}

public struct SortFilterValue: Hashable, Codable, Sendable {
    public var id: String
    public var index: Int32
    public var ascending: Bool

    public init(id: String, index: Int, ascending: Bool) {
        self.id = id
        self.index = Int32(index)
        self.ascending = ascending
    }
}
