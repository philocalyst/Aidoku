//
//  TextTable.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// A Markdown table element.
///
/// A table is a grid of cells arranged in rows and columns.
public struct TextTable: MarkdownContentProtocol, Sendable {
    public var _markdownContent: MarkdownContent {
        .init(blocks: [.table(columnAlignments: columnAlignments, rows: rows)])
    }

    private let columnAlignments: [RawTableColumnAlignment]
    private let rows: [RawTableRow]

    init(columnAlignments: [RawTableColumnAlignment], rows: [RawTableRow]) {
        self.columnAlignments = columnAlignments
        self.rows = rows
    }

    /// Creates a table with the given columns and rows.
    public init<Value: Sendable>(
        @TextTableColumnBuilder<Value> columns: () -> [TextTableColumn<Value>],
        @TextTableRowBuilder<Value> rows: () -> [TextTableRow<Value>]
    ) {
        self.init(rows().map(\.value), columns: columns)
    }

    /// Creates a table that computes its rows from a collection of data.
    public init<Data>(
        _ data: Data,
        @TextTableColumnBuilder<Data.Element> columns: () -> [TextTableColumn<Data.Element>]
    ) where Data: RandomAccessCollection, Data.Element: Sendable {
        let tableColumns = columns()

        let columnAlignments = tableColumns.map(\.alignment)
            .map(RawTableColumnAlignment.init)
        let header = RawTableRow(
            cells: tableColumns
                .map(\.title.inlines)
                .map(RawTableCell.init)
        )
        let body = data.map { value in
            RawTableRow(
                cells: tableColumns.map { column in
                    RawTableCell(content: column.content(value).inlines)
                }
            )
        }

        self.init(columnAlignments: columnAlignments, rows: CollectionOfOne(header) + body)
    }
}

extension RawTableColumnAlignment {
    init(_ alignment: TextTableColumnAlignment?) {
        switch alignment {
        case .none:
            self = .none
        case .leading:
            self = .left
        case .center:
            self = .center
        case .trailing:
            self = .right
        }
    }
}
