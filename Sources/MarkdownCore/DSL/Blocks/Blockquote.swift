//
//  Blockquote.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// A Markdown blockquote element.
///
/// Blockquote elements are typically used to quote text from another source.
public struct Blockquote: MarkdownContentProtocol, Sendable {
    public var _markdownContent: MarkdownContent {
        .init(blocks: [.blockquote(children: content.blocks)])
    }

    private let content: MarkdownContent

    /// Creates a blockquote element that includes the specified Markdown content.
    /// - Parameter content: A Markdown content builder that returns the content included in the blockquote.
    public init(@MarkdownContentBuilder content: () -> MarkdownContent) {
        self.content = content()
    }
}
