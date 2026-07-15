//
//  Code.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// A code span in a Markdown content block.
public struct Code: InlineContentProtocol, Sendable {
    public var _inlineContent: InlineContent {
        .init(inlines: [.code(text)])
    }

    private let text: String

    /// Creates a code span inline element.
    public init(_ text: String) {
        self.text = text
    }
}
