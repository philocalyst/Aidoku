//
//  ThematicBreak.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// A Markdown thematic break element.
///
/// Use a thematic break element to define thematic changes in the content.
public struct ThematicBreak: MarkdownContentProtocol, Sendable {
    public var _markdownContent: MarkdownContent {
        .init(blocks: [.thematicBreak])
    }

    public init() {}
}
