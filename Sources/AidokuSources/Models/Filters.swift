//
//  Filters.swift
//  AidokuSources
//
//  Runner-layer filter schema. Distinct from AidokuDomain.FilterValue (wire DTO
//  with SortFilterValue + range + Int check values). Local names intentionally
//  match the AidokuRunner surface used by builtin hosts.
//

import Foundation

/// Search filter values produced by source UIs / runners (not Domain wire DTO).
public enum FilterValue: Hashable, Codable, Sendable {
    case text(id: String, value: String)
    case sort(SortSelection)
    case check(id: String, value: Bool?)
    case select(id: String, value: String)
    case multiselect(id: String, included: [String], excluded: [String])
}

public struct SortSelection: Hashable, Codable, Sendable {
    public var index: Int
    public var ascending: Bool

    public init(index: Int, ascending: Bool) {
        self.index = index
        self.ascending = ascending
    }
}

public enum FilterDefinition: Hashable, Codable, Sendable {
    case text(placeholder: String?)
    case sort(canAscend: Bool, options: [String], defaultValue: SortSelection?)
    case check(canExclude: Bool, defaultValue: Bool?)
    case select(options: [String], ids: [String]?, defaultValue: String?)
    case multiselect(MultiselectFilter)
}

public struct MultiselectFilter: Hashable, Codable, Sendable {
    public var isGenre: Bool
    public var canExclude: Bool
    public var usesTagStyle: Bool
    public var options: [String]
    public var ids: [String]?

    public init(
        isGenre: Bool = false,
        canExclude: Bool = false,
        usesTagStyle: Bool = false,
        options: [String],
        ids: [String]? = nil
    ) {
        self.isGenre = isGenre
        self.canExclude = canExclude
        self.usesTagStyle = usesTagStyle
        self.options = options
        self.ids = ids
    }
}

public struct Filter: Hashable, Codable, Sendable, Identifiable {
    public var id: String
    public var title: String?
    public var value: FilterDefinition

    public init(id: String, title: String? = nil, value: FilterDefinition) {
        self.id = id
        self.title = title
        self.value = value
    }
}
