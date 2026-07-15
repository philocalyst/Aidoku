//
//  Paragraph.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// A Markdown paragraph element.
///
/// A paragraph is one structural unit of text. It can contain styled text, links, and images.
public struct Paragraph: MarkdownContentProtocol, Sendable {
    public var _markdownContent: MarkdownContent {
        .init(blocks: [.paragraph(content: content.inlines)])
    }

    private let content: InlineContent

    /// Creates a paragraph element.
    /// - Parameter content: An inline content builder that returns the inlines included in the paragraph.
    public init(@InlineContentBuilder content: () -> InlineContent) {
        self.content = content()
    }
}
