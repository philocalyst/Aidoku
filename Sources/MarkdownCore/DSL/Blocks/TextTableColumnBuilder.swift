//
//  TextTableColumnBuilder.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// A result builder that creates table columns from closures.
@resultBuilder
public enum TextTableColumnBuilder<RowValue> {
    public static func buildBlock(
        _ components: [TextTableColumn<RowValue>]...
    ) -> [TextTableColumn<RowValue>] {
        components.flatMap { $0 }
    }

    public static func buildExpression(
        _ expression: TextTableColumn<RowValue>
    ) -> [TextTableColumn<RowValue>] {
        [expression]
    }

    public static func buildArray(
        _ components: [[TextTableColumn<RowValue>]]
    ) -> [TextTableColumn<RowValue>] {
        components.flatMap { $0 }
    }

    public static func buildOptional(
        _ component: [TextTableColumn<RowValue>]?
    ) -> [TextTableColumn<RowValue>] {
        component ?? []
    }

    public static func buildEither(
        first component: [TextTableColumn<RowValue>]
    ) -> [TextTableColumn<RowValue>] {
        component
    }

    public static func buildEither(
        second component: [TextTableColumn<RowValue>]
    ) -> [TextTableColumn<RowValue>] {
        component
    }
}
