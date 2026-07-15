//
//  InlineContentBuilder.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// A result builder that you can use to compose Markdown inline content.
@resultBuilder
public enum InlineContentBuilder {
    public static func buildBlock(_ components: InlineContentProtocol...) -> InlineContent {
        .init(components)
    }

    public static func buildExpression(_ expression: InlineContentProtocol) -> InlineContent {
        expression._inlineContent
    }

    public static func buildExpression(_ expression: String) -> InlineContent {
        .init(expression)
    }

    public static func buildArray(_ components: [InlineContentProtocol]) -> InlineContent {
        .init(components)
    }

    public static func buildOptional(_ component: InlineContentProtocol?) -> InlineContent {
        component?._inlineContent ?? .init()
    }

    public static func buildEither(first component: InlineContentProtocol) -> InlineContent {
        component._inlineContent
    }

    public static func buildEither(second component: InlineContentProtocol) -> InlineContent {
        component._inlineContent
    }
}
