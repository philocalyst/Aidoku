//
//  Emphasis.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// An emphasized text in a Markdown content block.
public struct Emphasis: InlineContentProtocol, Sendable {
    public var _inlineContent: InlineContent {
        .init(inlines: [.emphasis(children: content.inlines)])
    }

    private let content: InlineContent

    init(content: InlineContent) {
        self.content = content
    }

    /// Creates an emphasized inline by applying the emphasis style to a string.
    public init(_ text: String) {
        self.init(content: .init(inlines: [.text(text)]))
    }

    /// Creates an emphasized inline by applying the emphasis style to other inline content.
    public init(@InlineContentBuilder content: () -> InlineContent) {
        self.init(content: content())
    }
}
