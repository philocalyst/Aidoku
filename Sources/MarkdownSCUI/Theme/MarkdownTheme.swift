//
//  MarkdownTheme.swift
//  MarkdownSCUI
//
//  SCUI rendering helpers on top of MarkdownCore's pure MarkdownTheme.
//  Theme *values* live in MarkdownCore; ViewBuilder overrides live in
//  MarkdownViewStyles.
//

import Foundation
import MarkdownCore
import SwiftCrossUI

// Re-export Core theme as the single source of truth for pure style values.
// (Types are available via `import MarkdownCore` from this module's dependents
// only if they import MarkdownCore themselves; SCUI consumers use Core types
// through SCUI APIs that take MarkdownTheme.)

extension MarkdownTheme {
    /// Body text size used when resolving relative units / fonts.
    public var baseFontProperties: FontProperties { text.fontProperties }

    /// Text attributes for a heading level (1…6).
    public func headingFont(level: Int) -> TextAttributes {
        headingAttributes(level: level)
    }

    /// Resolved top/bottom padding for a heading level.
    public func headingSpacing(level: Int) -> EdgeInsets {
        let margin = headingMargin(level: level)
        let font = baseFontProperties
        return EdgeInsets(
            top: margin.top.scuiPoints(relativeTo: font),
            bottom: margin.bottom.scuiPoints(relativeTo: font),
            leading: 0,
            trailing: 0
        )
    }

    public var paragraphSpacing: EdgeInsets {
        paragraph.scuiBlockPadding(relativeTo: baseFontProperties)
    }

    public var blockquoteSpacing: EdgeInsets {
        blockquote.scuiBlockPadding(relativeTo: baseFontProperties)
    }

    public var codeBlockSpacing: EdgeInsets {
        codeBlock.scuiBlockPadding(relativeTo: baseFontProperties)
    }

    public var listItemSpacing: EdgeInsets {
        listItem.scuiBlockPadding(relativeTo: baseFontProperties)
    }

    public var listSpacing: EdgeInsets {
        list.scuiBlockPadding(relativeTo: baseFontProperties)
    }

    public var tableSpacing: EdgeInsets {
        EdgeInsets(
            top: 0,
            bottom: max(table.cellPadding.scuiPoints(relativeTo: baseFontProperties), 8),
            leading: 0,
            trailing: 0
        )
    }

    public var thematicBreakSpacing: EdgeInsets {
        thematicBreak.scuiBlockPadding(relativeTo: baseFontProperties)
    }

    public var blockquoteBarColor: Color {
        blockquote.leadingBarColor?.scuiColor ?? Color(white: 0.75)
    }

    public var blockquoteBarWidth: Int {
        max(0, Int(blockquote.leadingBarWidth.rounded()))
    }

    public var codeBlockBackground: Color {
        codeBlock.backgroundColor?.scuiColor ?? Color.clear
    }

    public var thematicBreakColor: Color {
        thematicBreak.borderColor?.scuiColor ?? Color(white: 0.8)
    }

    public var tableBorderColor: Color {
        table.borderColor?.scuiColor ?? Color(white: 0.85)
    }

    public var tableHeaderBackground: Color {
        table.headerBackground?.scuiColor ?? Color(white: 0.94)
    }

    public var tableAltRowBackground: Color {
        table.alternateRowBackground?.scuiColor ?? Color(white: 0.97)
    }

    public var linkColor: Color {
        link.foregroundColor?.scuiColor ?? .blue
    }

    /// Document background color when the theme defines one.
    public var backgroundColor: Color? {
        documentBackground?.scuiColor
    }

    public var taskCheckedMarker: String { taskListMarker.checkedSymbol }
    public var taskUncheckedMarker: String { taskListMarker.uncheckedSymbol }

    /// Bullet marker string for the given nested list level.
    public func bulletMarker(level: Int) -> String {
        // Cycle disc → circle → square for nested lists (MarkdownUI default).
        let cycle: [ListMarkerValues.BulletStyle] = [
            listMarker.bullet, .circle, .square, .dash,
        ]
        let style = cycle[level % cycle.count]
        switch style {
        case .disc: return "•"
        case .circle: return "◦"
        case .square: return "▪"
        case .dash: return "–"
        }
    }

    /// Numbered list marker for a 1-based index at the given nesting level.
    ///
    /// Nested levels cycle decimal → lower-alpha → lower-roman (MarkdownUI-like).
    public func numberedMarker(index: Int, level: Int = 0) -> String {
        let styles: [ListMarkerValues.NumberStyle] = [
            listMarker.number, .lowerAlpha, .lowerRoman,
        ]
        let style = styles[level % styles.count]
        return "\(style.format(index))."
    }
}

// MARK: - Fluent SCUI conveniences that accept concrete attributes

extension MarkdownTheme {
    /// Replace the body text attributes.
    public func text(_ attributes: TextAttributes) -> MarkdownTheme {
        var copy = self
        copy.text = attributes
        return copy
    }

    /// Replace the code span attributes.
    public func code(_ attributes: TextAttributes) -> MarkdownTheme {
        var copy = self
        copy.code = attributes
        return copy
    }

    /// Replace the emphasis attributes.
    public func emphasis(_ attributes: TextAttributes) -> MarkdownTheme {
        var copy = self
        copy.emphasis = attributes
        return copy
    }

    /// Replace the strong attributes.
    public func strong(_ attributes: TextAttributes) -> MarkdownTheme {
        var copy = self
        copy.strong = attributes
        return copy
    }

    /// Replace the strikethrough attributes.
    public func strikethrough(_ attributes: TextAttributes) -> MarkdownTheme {
        var copy = self
        copy.strikethrough = attributes
        return copy
    }

    /// Replace the link attributes.
    public func link(_ attributes: TextAttributes) -> MarkdownTheme {
        var copy = self
        copy.link = attributes
        return copy
    }
}
