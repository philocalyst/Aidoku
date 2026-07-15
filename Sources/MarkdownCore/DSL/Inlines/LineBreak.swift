//
//  LineBreak.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// A line break in a Markdown content block.
///
/// You can use a line break inline to force line breaks in a text.
public struct LineBreak: InlineContentProtocol, Sendable {
    /// Creates a line break inline.
    public init() {}

    public var _inlineContent: InlineContent {
        .init(inlines: [.lineBreak])
    }
}
