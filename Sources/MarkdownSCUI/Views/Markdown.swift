//
//  Markdown.swift
//  MarkdownSCUI
//
//  Primary SwiftCrossUI Markdown view — MarkdownUI-shaped API.
//

import Foundation
import MarkdownCore
import SwiftCrossUI

/// A view that displays read-only Markdown content using SwiftCrossUI.
///
/// Compatible with GitHub Flavored Markdown (parsed by cmark-gfm via
/// MarkdownCore): headings, paragraphs, emphasis, strong, strikethrough, code,
/// links, images, blockquotes, lists including task lists, fenced code blocks,
/// tables, thematic breaks, and HTML blocks.
///
/// ```swift
/// Markdown("**Hello** [world](https://example.com)")
///     .markdownTheme(.gitHub)
/// ```
public struct Markdown: View {
    private let content: MarkdownContent
    private let baseURL: URL?
    private let imageBaseURL: URL?

    /// Creates a Markdown view from pre-parsed content.
    public init(_ content: MarkdownContent, baseURL: URL? = nil, imageBaseURL: URL? = nil) {
        self.content = content
        self.baseURL = baseURL
        self.imageBaseURL = imageBaseURL ?? baseURL
    }

    /// Creates a Markdown view by parsing a Markdown-formatted string.
    public init(_ markdown: String, baseURL: URL? = nil, imageBaseURL: URL? = nil) {
        self.init(MarkdownContent(markdown), baseURL: baseURL, imageBaseURL: imageBaseURL)
    }

    /// Creates a Markdown view from a content builder.
    public init(
        baseURL: URL? = nil,
        imageBaseURL: URL? = nil,
        @MarkdownContentBuilder content: () -> MarkdownContent
    ) {
        self.init(content(), baseURL: baseURL, imageBaseURL: imageBaseURL)
    }

    @Environment(\.markdownTheme) private var theme

    public var body: some View {
        let blocks = content.blocks
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { index, block in
                BlockNodeView(block: block, index: index)
            }
        }
        .environment(\.markdownBaseURL, baseURL)
        .environment(\.markdownImageBaseURL, imageBaseURL)
        .markdownOptionalForeground(theme.text.scuiForegroundColor)
        .markdownOptionalBackground(theme.backgroundColor)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension Markdown {
    /// Structure dump of the underlying content (for tests / debugging).
    public var structureDump: String {
        MarkdownStructureDump.dump(content)
    }

    /// The parsed content value.
    public var markdownContent: MarkdownContent { content }
}

extension View {
    /// Applies an optional background color.
    @ViewBuilder
    func markdownOptionalBackground(_ color: Color?) -> some View {
        if let color {
            self.background(color)
        } else {
            self
        }
    }

    /// Applies an optional foreground color.
    @ViewBuilder
    func markdownOptionalForeground(_ color: Color?) -> some View {
        if let color {
            self.foregroundColor(color)
        } else {
            self
        }
    }
}
