//
//  SavedSearch.swift
//  AidokuDomain
//

/// A named source search (query + enabled filters).
public struct SavedSearch: Hashable, Codable, Sendable, Identifiable {
    public var id: String { name }
    public var name: String
    public var search: String?
    public var filters: [FilterValue]

    public init(name: String, search: String? = nil, filters: [FilterValue] = []) {
        self.name = name
        self.search = search
        self.filters = filters
    }
}
