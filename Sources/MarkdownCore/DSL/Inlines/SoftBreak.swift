//
//  SoftBreak.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// A soft break in a Markdown content block.
///
/// Soft breaks are typically rendered as a space.
public struct SoftBreak: InlineContentProtocol, Sendable {
    /// Creates a soft break inline element.
    public init() {}

    public var _inlineContent: InlineContent {
        .init(inlines: [.softBreak])
    }
}

extension SoftBreak {
    /// How a soft break should be treated when converting to display text.
    public enum Mode: Sendable, Hashable, Codable {
        /// Treat a soft break as a space.
        case space
        /// Treat a soft break as a line break.
        case lineBreak
    }
}
