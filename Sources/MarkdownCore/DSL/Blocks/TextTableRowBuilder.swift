//
//  TextTableRowBuilder.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// A result builder that creates table rows from closures.
@resultBuilder
public enum TextTableRowBuilder<Value: Sendable> {
    public static func buildBlock(_ components: [TextTableRow<Value>]...) -> [TextTableRow<Value>] {
        components.flatMap { $0 }
    }

    public static func buildExpression(_ expression: TextTableRow<Value>) -> [TextTableRow<Value>] {
        [expression]
    }

    public static func buildArray(_ components: [[TextTableRow<Value>]]) -> [TextTableRow<Value>] {
        components.flatMap { $0 }
    }

    public static func buildOptional(_ component: [TextTableRow<Value>]?) -> [TextTableRow<Value>] {
        component ?? []
    }

    public static func buildEither(first component: [TextTableRow<Value>]) -> [TextTableRow<Value>] {
        component
    }

    public static func buildEither(second component: [TextTableRow<Value>]) -> [TextTableRow<Value>] {
        component
    }
}
