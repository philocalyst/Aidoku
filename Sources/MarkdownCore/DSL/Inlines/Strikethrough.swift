//
//  Strikethrough.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// A deleted or redacted text in a Markdown content block.
public struct Strikethrough: InlineContentProtocol, Sendable {
    public var _inlineContent: InlineContent {
        .init(inlines: [.strikethrough(children: content.inlines)])
    }

    private let content: InlineContent

    init(content: InlineContent) {
        self.content = content
    }

    /// Creates a deleted inline by applying the deleted style to a string.
    public init(_ text: String) {
        self.init(content: .init(inlines: [.text(text)]))
    }

    /// Creates a deleted inline by applying the deleted style to other inline content.
    public init(@InlineContentBuilder content: () -> InlineContent) {
        self.init(content: content())
    }
}
