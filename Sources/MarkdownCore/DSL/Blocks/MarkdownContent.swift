//
//  MarkdownContent.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// A protocol that represents any Markdown content.
public protocol MarkdownContentProtocol {
    var _markdownContent: MarkdownContent { get }
}

/// A Markdown content value.
///
/// A Markdown content value consists of a sequence of blocks – structural elements like
/// paragraphs, blockquotes, lists, headings, thematic breaks, and code blocks. Some blocks,
/// like blockquotes and list items, contain other blocks; others, like headings and paragraphs,
/// have inline text, links, emphasized text, etc.
///
/// You can create a Markdown content value by passing a Markdown-formatted string to
/// ``init(_:)``, or by composing blocks with a ``MarkdownContentBuilder``.
public struct MarkdownContent: Equatable, Sendable, MarkdownContentProtocol {
    /// Returns a Markdown content value with the sum of the contents of all the container blocks
    /// present in this content.
    ///
    /// You can use this property to access the contents of a blockquote or a list. Returns `nil` if
    /// there are no container blocks.
    public var childContent: MarkdownContent? {
        let children = blocks.flatMap(\.children)
        return children.isEmpty ? nil : .init(blocks: children)
    }

    public var _markdownContent: MarkdownContent { self }

    /// The parsed / composed block nodes that form this content.
    public let blocks: [BlockNode]

    /// Creates content from an array of block nodes.
    public init(blocks: [BlockNode] = []) {
        self.blocks = blocks
    }

    /// Creates content from a single block node.
    public init(block: BlockNode) {
        self.init(blocks: [block])
    }

    /// Creates content by flattening multiple content values.
    public init(_ components: [MarkdownContentProtocol]) {
        self.init(blocks: components.map(\._markdownContent).flatMap(\.blocks))
    }

    /// Creates a Markdown content value from a Markdown-formatted string.
    /// - Parameter markdown: A Markdown-formatted string.
    public init(_ markdown: String) {
        self.init(blocks: .init(markdown: markdown))
    }

    /// Creates a Markdown content value composed of any number of blocks.
    /// - Parameter content: A Markdown content builder that returns the blocks that form the content.
    public init(@MarkdownContentBuilder content: () -> MarkdownContent) {
        self.init(blocks: content().blocks)
    }

    /// Renders this Markdown content value as a Markdown-formatted text.
    public func renderMarkdown() -> String {
        let result = blocks.renderMarkdown()
        return result.hasSuffix("\n") ? String(result.dropLast()) : result
    }

    /// Renders this Markdown content value as plain text.
    public func renderPlainText() -> String {
        let result = blocks.renderPlainText()
        return result.hasSuffix("\n") ? String(result.dropLast()) : result
    }

    /// Renders this Markdown content value as HTML code.
    public func renderHTML() -> String {
        blocks.renderHTML()
    }
}
