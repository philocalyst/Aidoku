//
//  TextTableRow.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// A row that represents a data value in a table.
public struct TextTableRow<Value>: Sendable where Value: Sendable {
    let value: Value

    /// Creates a table row for the given value.
    public init(_ value: Value) {
        self.value = value
    }
}
