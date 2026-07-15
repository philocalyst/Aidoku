//
//  Category.swift
//  AidokuDomain
//

import Foundation

/// User library category / folder.
public struct Category: Hashable, Codable, Sendable, Identifiable {
    public var id: String { title }

    public var title: String
    public var sort: Int
    /// When true, this is a filter-group container rather than a plain category.
    public var isGroup: Bool
    /// Opaque blob for filter-group payload (encoded library filters).
    public var data: Data?

    public init(
        title: String,
        sort: Int = 0,
        isGroup: Bool = false,
        data: Data? = nil
    ) {
        self.title = title
        self.sort = sort
        self.isGroup = isGroup
        self.data = data
    }
}

/// Source listing (e.g. "Popular", "Latest").
public struct Listing: Hashable, Codable, Sendable, Identifiable {
    public var id: String { name }
    public var name: String
    public var flags: Int32

    public init(name: String, flags: Int32 = 0) {
        self.name = name
        self.flags = flags
    }
}
