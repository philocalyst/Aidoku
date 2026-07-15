//
//  FilterModels.swift
//  AidokuAppUI
//

import Foundation

public enum FilterKind: String, Hashable, Codable, Sendable, CaseIterable {
    case check
    case select
    case multiSelect
    case sort
}

public struct FilterDescriptor: Hashable, Codable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var kind: FilterKind
    public var options: [String]
    public var canExclude: Bool

    public init(
        id: String = UUID().uuidString,
        name: String,
        kind: FilterKind,
        options: [String] = [],
        canExclude: Bool = false
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.options = options
        self.canExclude = canExclude
    }
}

public struct FilterState: Hashable, Codable, Sendable {
    public var enabledChecks: Set<String>
    public var selectedValues: [String: String]
    public var multiSelected: [String: Set<String>]
    public var sortKey: String?
    public var sortAscending: Bool

    public init(
        enabledChecks: Set<String> = [],
        selectedValues: [String: String] = [:],
        multiSelected: [String: Set<String>] = [:],
        sortKey: String? = nil,
        sortAscending: Bool = true
    ) {
        self.enabledChecks = enabledChecks
        self.selectedValues = selectedValues
        self.multiSelected = multiSelected
        self.sortKey = sortKey
        self.sortAscending = sortAscending
    }

    public var activeCount: Int {
        enabledChecks.count
            + selectedValues.count
            + multiSelected.values.reduce(0) { $0 + $1.count }
            + (sortKey == nil ? 0 : 1)
    }
}
