//
//  InlineImage.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// An image in a Markdown content block.
public struct InlineImage: InlineContentProtocol, Sendable {
    public var _inlineContent: InlineContent {
        .init(inlines: [.image(source: source, children: content.inlines)])
    }

    private let source: String
    private let content: InlineContent

    init(source: String, content: InlineContent) {
        self.source = source
        self.content = content
    }

    /// Creates an inline image with the given source.
    public init(source: URL) {
        self.init(source: source.absoluteString, content: .init())
    }

    /// Creates an inline image with an alternate text.
    public init(_ text: String, source: URL) {
        self.init(source: source.absoluteString, content: .init(inlines: [.text(text)]))
    }
}
