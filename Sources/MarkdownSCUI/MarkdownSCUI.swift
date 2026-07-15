//
//  MarkdownSCUI.swift
//  MarkdownSCUI
//
//  Module umbrella — MarkdownUI-style rendering for SwiftCrossUI.
//
//  Layout:
//  - Theme/           SCUI bridges on MarkdownCore.MarkdownTheme + View styles
//  - Views/           Markdown view + block/inline renderers
//  - Extensibility/   Image providers + code highlighters
//  - Environment/     Theme / provider / openURL modifiers
//  - Utility/         TextRun, structure dump, run builder, SCUI attribute map
//
//  Parse / AST / DSL: MarkdownCore (single source of truth). SCUI only renders.
//

@_exported import MarkdownCore

// Public views:
//   Markdown
//
// Public core (re-exported MarkdownCore):
//   MarkdownContent, BlockNode, InlineNode, MarkdownTheme, TextAttributes,
//   MarkdownContentBuilder, SoftBreak, Heading, Paragraph, …
//
// Public SCUI-only:
//   TextRun, MarkdownViewStyles, MarkdownStructureDump, RenderTreeNode
//   BlockConfiguration, CodeBlockConfiguration, TableCellConfiguration
//   ListMarkerConfiguration, TaskListMarkerConfiguration
//
// Public theme:
//   MarkdownTheme.basic, MarkdownTheme.gitHub, MarkdownTheme.docC
//   MarkdownViewStyles.basic / .gitHub / .docC
//
// Public modifiers:
//   .markdownTheme(_:)
//   .markdownViewStyles(_:)
//   .markdownTextStyle(_:_:) / .markdownTextStyle(_:)
//   .markdownBlockStyle(_:_:)  // paragraph, code, table cell, markers, thematic break
//   .markdownImageProvider(_:)
//   .markdownInlineImageProvider(_:)
//   .markdownCodeSyntaxHighlighter(_:)
//   .markdownSoftBreakMode(_:)
//   .onOpenURL(_:)
//
// Public providers:
//   DefaultImageProvider, LocalFileImageProvider
//   DefaultInlineImageProvider, LocalFileInlineImageProvider
//   PlainTextCodeSyntaxHighlighter, BasicKeywordCodeSyntaxHighlighter
//
// Public test helpers:
//   MarkdownStructureDump, RenderTreeNode
