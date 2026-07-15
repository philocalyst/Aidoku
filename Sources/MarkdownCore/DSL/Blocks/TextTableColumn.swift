//
//  TextTableColumn.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// A column that displays styled text or images for each row in a table element.
public struct TextTableColumn<RowValue> {
    let alignment: TextTableColumnAlignment?
    let title: InlineContent
    let content: (RowValue) -> InlineContent

    /// Creates a column with a styled title and values.
    public init(
        alignment: TextTableColumnAlignment? = nil,
        @InlineContentBuilder title: () -> InlineContent,
        @InlineContentBuilder content: @escaping (RowValue) -> InlineContent
    ) {
        self.alignment = alignment
        self.title = title()
        self.content = content
    }

    /// Creates a column with a styled title and unstyled row values.
    public init<V>(
        alignment: TextTableColumnAlignment? = nil,
        @InlineContentBuilder title: () -> InlineContent,
        value: KeyPath<RowValue, V>
    ) where V: LosslessStringConvertible {
        self.init(alignment: alignment, title: title) { rowValue in
            rowValue[keyPath: value].description
        }
    }

    /// Creates a column with an unstyled title and styled row values.
    public init(
        alignment: TextTableColumnAlignment? = nil,
        title: String,
        @InlineContentBuilder content: @escaping (RowValue) -> InlineContent
    ) {
        self.init(alignment: alignment, title: { title }, content: content)
    }

    /// Creates a column with unstyled title and row values.
    public init<V>(
        alignment: TextTableColumnAlignment? = nil,
        title: String,
        value: KeyPath<RowValue, V>
    ) where V: LosslessStringConvertible {
        self.init(alignment: alignment, title: { title }, value: value)
    }
}
