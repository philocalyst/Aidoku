//
//  ListItem.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// A Markdown list item.
///
/// You can use list items to compose bulleted and numbered lists.
public struct ListItem: Hashable, Sendable {
    /// Nested block children that form this list item.
    public let children: [BlockNode]

    /// Creates a list item from raw block children.
    public init(children: [BlockNode]) {
        self.children = children
    }

    /// Creates a single-paragraph list item from plain text.
    public init(_ text: String) {
        self.init(children: [.paragraph(content: [.text(text)])])
    }

    /// Creates a list item from a Markdown content builder.
    public init(@MarkdownContentBuilder content: () -> MarkdownContent) {
        self.init(children: content().blocks)
    }
}
