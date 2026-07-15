//
//  CodeBlock.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// A Markdown code block element.
///
/// Pre-formatted code blocks are used for writing about programming or markup source code.
/// Rather than forming normal paragraphs, the lines of a code block are interpreted literally.
public struct CodeBlock: MarkdownContentProtocol, Sendable {
    public var _markdownContent: MarkdownContent {
        .init(blocks: [.codeBlock(fenceInfo: language, content: content)])
    }

    private let language: String?
    private let content: String

    /// Creates a code block with an optional language tag and literal content.
    public init(language: String? = nil, content: String) {
        self.language = language
        self.content = content
    }

    /// Creates a code block with content provided by a closure.
    public init(language: String? = nil, content: () -> String) {
        self.init(language: language, content: content())
    }
}
