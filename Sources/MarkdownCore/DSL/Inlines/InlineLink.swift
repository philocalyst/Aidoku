//
//  InlineLink.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// An inline content that can navigate to a URL.
public struct InlineLink: InlineContentProtocol, Sendable {
    public var _inlineContent: InlineContent {
        .init(inlines: [.link(destination: destination, children: content.inlines)])
    }

    private let destination: String
    private let content: InlineContent

    init(destination: String, content: InlineContent) {
        self.destination = destination
        self.content = content
    }

    /// Creates a link to a given destination with an unstyled text title.
    public init(_ text: String, destination: URL) {
        self.init(destination: destination.absoluteString, content: .init(inlines: [.text(text)]))
    }

    /// Creates a link to a given destination with a title composed of other inlines.
    public init(destination: URL, @InlineContentBuilder content: () -> InlineContent) {
        self.init(destination: destination.absoluteString, content: content())
    }
}
