//
//  InlineContent.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// A protocol that represents any Markdown inline content.
public protocol InlineContentProtocol {
    var _inlineContent: InlineContent { get }
}

/// A Markdown inline content value.
///
/// A Markdown inline content value represents the inline text inside a leaf Markdown block,
/// like a paragraph, heading, or table cell. Some inline elements, like emphasized or strong
/// text, can contain other inlines, allowing a piece of text to have multiple styles
/// simultaneously.
public struct InlineContent: Equatable, Sendable, InlineContentProtocol {
    public var _inlineContent: InlineContent { self }

    /// The inline nodes that form this content.
    public let inlines: [InlineNode]

    /// Creates content from an array of inline nodes.
    public init(inlines: [InlineNode] = []) {
        self.inlines = inlines
    }

    /// Creates content by flattening multiple content values.
    public init(_ components: [InlineContentProtocol]) {
        self.init(inlines: components.map(\._inlineContent).flatMap(\.inlines))
    }

    /// Creates content from a plain text string.
    public init(_ text: String) {
        self.init(inlines: [.text(text)])
    }
}
