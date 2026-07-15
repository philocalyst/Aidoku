//
//  Strong.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// A strong text in a Markdown content block.
public struct Strong: InlineContentProtocol, Sendable {
    public var _inlineContent: InlineContent {
        .init(inlines: [.strong(children: content.inlines)])
    }

    private let content: InlineContent

    init(content: InlineContent) {
        self.content = content
    }

    /// Creates a strong inline by applying the strong style to a string.
    public init(_ text: String) {
        self.init(content: .init(inlines: [.text(text)]))
    }

    /// Creates a strong inline by applying the strong style to other inline content.
    public init(@InlineContentBuilder content: () -> InlineContent) {
        self.init(content: content())
    }
}
