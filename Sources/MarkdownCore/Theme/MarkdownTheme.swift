//
//  MarkdownTheme.swift
//  MarkdownCore
//
//  Pure value-type Markdown theme (no SwiftUI ViewBuilder).
//  Suitable for SCUI or any other renderer that maps values → views.
//

import Foundation

/// A complete set of pure styling values for rendering Markdown content.
///
/// Unlike MarkdownUI's `Theme` (which stores `ViewBuilder` closures), this type is
/// fully `Sendable` data and can cross isolation domains freely. A future SCUI
/// renderer consumes these values when laying out blocks and inlines.
public struct MarkdownTheme: Hashable, Sendable, Codable {
    // MARK: - Inline text styles

    public var text: TextAttributes
    public var code: TextAttributes
    public var emphasis: TextAttributes
    public var strong: TextAttributes
    public var strikethrough: TextAttributes
    public var link: TextAttributes

    // MARK: - Heading text styles (levels 1…6)

    public var h1: TextAttributes
    public var h2: TextAttributes
    public var h3: TextAttributes
    public var h4: TextAttributes
    public var h5: TextAttributes
    public var h6: TextAttributes

    // MARK: - Block chrome

    public var paragraph: BlockStyleValues
    public var blockquote: BlockStyleValues
    public var codeBlock: BlockStyleValues
    public var thematicBreak: BlockStyleValues
    public var list: BlockStyleValues
    public var listItem: BlockStyleValues
    public var headingMargins: [Int: BlockMargin]

    public var listMarker: ListMarkerValues
    public var taskListMarker: TaskListMarkerValues
    public var table: TableStyleValues

    /// Optional full-document background (e.g. GitHub page canvas).
    public var documentBackground: RGBAColor?

    /// Soft-break rendering mode.
    public var softBreakMode: SoftBreak.Mode

    public init(
        text: TextAttributes = .init(),
        code: TextAttributes = .init(),
        emphasis: TextAttributes = .init(),
        strong: TextAttributes = .init(),
        strikethrough: TextAttributes = .init(),
        link: TextAttributes = .init(),
        h1: TextAttributes = .init(),
        h2: TextAttributes = .init(),
        h3: TextAttributes = .init(),
        h4: TextAttributes = .init(),
        h5: TextAttributes = .init(),
        h6: TextAttributes = .init(),
        paragraph: BlockStyleValues = .init(),
        blockquote: BlockStyleValues = .init(),
        codeBlock: BlockStyleValues = .init(),
        thematicBreak: BlockStyleValues = .init(),
        list: BlockStyleValues = .init(),
        listItem: BlockStyleValues = .init(),
        headingMargins: [Int: BlockMargin] = [:],
        listMarker: ListMarkerValues = .init(),
        taskListMarker: TaskListMarkerValues = .init(),
        table: TableStyleValues = .init(),
        documentBackground: RGBAColor? = nil,
        softBreakMode: SoftBreak.Mode = .space
    ) {
        self.text = text
        self.code = code
        self.emphasis = emphasis
        self.strong = strong
        self.strikethrough = strikethrough
        self.link = link
        self.h1 = h1
        self.h2 = h2
        self.h3 = h3
        self.h4 = h4
        self.h5 = h5
        self.h6 = h6
        self.paragraph = paragraph
        self.blockquote = blockquote
        self.codeBlock = codeBlock
        self.thematicBreak = thematicBreak
        self.list = list
        self.listItem = listItem
        self.headingMargins = headingMargins
        self.listMarker = listMarker
        self.taskListMarker = taskListMarker
        self.table = table
        self.documentBackground = documentBackground
        self.softBreakMode = softBreakMode
    }

    /// Text attributes for a heading level (1…6). Falls back to ``text`` outside range.
    public func headingAttributes(level: Int) -> TextAttributes {
        switch level {
        case 1: return h1
        case 2: return h2
        case 3: return h3
        case 4: return h4
        case 5: return h5
        case 6: return h6
        default: return text
        }
    }

    /// Margin for a heading level.
    public func headingMargin(level: Int) -> BlockMargin {
        headingMargins[level] ?? .em(top: 0.8, bottom: 0.4)
    }
}

// MARK: - Fluent builders

extension MarkdownTheme {
    public func text(_ transform: (TextAttributes) -> TextAttributes) -> MarkdownTheme {
        var copy = self
        copy.text = transform(text)
        return copy
    }

    public func code(_ transform: (TextAttributes) -> TextAttributes) -> MarkdownTheme {
        var copy = self
        copy.code = transform(code)
        return copy
    }

    public func emphasis(_ transform: (TextAttributes) -> TextAttributes) -> MarkdownTheme {
        var copy = self
        copy.emphasis = transform(emphasis)
        return copy
    }

    public func strong(_ transform: (TextAttributes) -> TextAttributes) -> MarkdownTheme {
        var copy = self
        copy.strong = transform(strong)
        return copy
    }

    public func strikethrough(_ transform: (TextAttributes) -> TextAttributes) -> MarkdownTheme {
        var copy = self
        copy.strikethrough = transform(strikethrough)
        return copy
    }

    public func link(_ transform: (TextAttributes) -> TextAttributes) -> MarkdownTheme {
        var copy = self
        copy.link = transform(link)
        return copy
    }

    public func heading(
        _ level: Int,
        _ transform: (TextAttributes) -> TextAttributes
    ) -> MarkdownTheme {
        var copy = self
        switch level {
        case 1: copy.h1 = transform(h1)
        case 2: copy.h2 = transform(h2)
        case 3: copy.h3 = transform(h3)
        case 4: copy.h4 = transform(h4)
        case 5: copy.h5 = transform(h5)
        case 6: copy.h6 = transform(h6)
        default: break
        }
        return copy
    }

    public func paragraph(_ transform: (BlockStyleValues) -> BlockStyleValues) -> MarkdownTheme {
        var copy = self
        copy.paragraph = transform(paragraph)
        return copy
    }

    public func blockquote(_ transform: (BlockStyleValues) -> BlockStyleValues) -> MarkdownTheme {
        var copy = self
        copy.blockquote = transform(blockquote)
        return copy
    }

    public func codeBlock(_ transform: (BlockStyleValues) -> BlockStyleValues) -> MarkdownTheme {
        var copy = self
        copy.codeBlock = transform(codeBlock)
        return copy
    }
}

// MARK: - Built-in themes
//
// Value ports of MarkdownUI 2.4.1 `Theme.basic` / `.gitHub` / `.docC`
// (light palettes; SCUI has no asset-based dark adaptive colors here).

extension MarkdownTheme {
    /// A minimal default theme inspired by MarkdownUI's `basic` theme.
    public static let basic: MarkdownTheme = {
        var theme = MarkdownTheme()

        // MarkdownUI basic: monospaced code at 0.94em
        theme.code = TextAttributes(
            fontProperties: FontProperties(
                familyVariant: .monospaced,
                size: FontProperties.defaultSize,
                scale: 0.94
            )
        )

        theme.strong = TextAttributes(
            fontProperties: FontProperties(weight: .semibold)
        )

        theme.emphasis = TextAttributes(
            fontProperties: FontProperties(style: .italic)
        )

        theme.strikethrough = TextAttributes(
            strikethrough: .single
        )

        theme.link = TextAttributes(
            foregroundColor: RGBAColor(hex: 0x007AFF)
        )

        // MarkdownUI basic headings use semibold + em scales 2 / 1.5 / 1.17 / 1 / 0.83 / 0.67
        theme.h1 = TextAttributes(
            fontProperties: FontProperties(weight: .semibold, scale: 2.0)
        )
        theme.h2 = TextAttributes(
            fontProperties: FontProperties(weight: .semibold, scale: 1.5)
        )
        theme.h3 = TextAttributes(
            fontProperties: FontProperties(weight: .semibold, scale: 1.17)
        )
        theme.h4 = TextAttributes(
            fontProperties: FontProperties(weight: .semibold, scale: 1.0)
        )
        theme.h5 = TextAttributes(
            fontProperties: FontProperties(weight: .semibold, scale: 0.83)
        )
        theme.h6 = TextAttributes(
            fontProperties: FontProperties(weight: .semibold, scale: 0.67)
        )

        theme.paragraph = BlockStyleValues(
            margin: .em(top: 0, bottom: 1.0)
        )

        theme.blockquote = BlockStyleValues(
            margin: .em(top: 0, bottom: 1.0),
            padding: .em(top: 0, bottom: 0),
            leadingBarWidth: 0 // basic uses padding, not a bar; SCUI draws mild bar via defaults
        )

        theme.codeBlock = BlockStyleValues(
            margin: .em(top: 0, bottom: 1.0),
            padding: .rem(top: 0, bottom: 0),
            cornerRadius: 0
        )

        theme.thematicBreak = BlockStyleValues(
            margin: .em(top: 2.0, bottom: 2.0),
            borderColor: RGBAColor(hex: 0xC6C6C8),
            borderWidth: 1
        )

        theme.list = BlockStyleValues(
            margin: .em(top: 0, bottom: 1.0)
        )

        theme.listItem = BlockStyleValues(
            margin: .em(top: 0.15, bottom: 0.15)
        )

        theme.table = TableStyleValues(
            borderColor: RGBAColor(hex: 0xC6C6C8),
            borderWidth: 1,
            cellPadding: .em(0.5)
        )

        // MarkdownUI basic heading margins ≈ rem(1.5) top / rem(1) bottom
        theme.headingMargins = [
            1: .rem(top: 1.5, bottom: 1.0),
            2: .rem(top: 1.5, bottom: 1.0),
            3: .rem(top: 1.5, bottom: 1.0),
            4: .rem(top: 1.5, bottom: 1.0),
            5: .rem(top: 1.5, bottom: 1.0),
            6: .rem(top: 1.5, bottom: 1.0),
        ]

        return theme
    }()

    /// A GitHub-inspired theme (light palette from MarkdownUI `Theme.gitHub`).
    public static let gitHub: MarkdownTheme = {
        var theme = MarkdownTheme.basic

        // Light palette from MarkdownUI Theme+GitHub.swift
        let fg = RGBAColor(hex: 0x060606)
        let tertiary = RGBAColor(hex: 0x6B6E7B) // secondaryText / tertiaryText (same light value)
        let link = RGBAColor(hex: 0x2C65CF)
        let secondaryBg = RGBAColor(hex: 0xF7F7F9)
        let border = RGBAColor(hex: 0xE4E4E8)
        let divider = RGBAColor(hex: 0xD0D0D3)
        let checkbox = RGBAColor(hex: 0xB9B9BB)

        theme.documentBackground = .white
        theme.text = TextAttributes(
            fontProperties: FontProperties(size: 16),
            foregroundColor: fg
        )

        theme.code = TextAttributes(
            fontProperties: FontProperties(
                familyVariant: .monospaced,
                size: 16,
                scale: 0.85
            ),
            backgroundColor: secondaryBg
        )

        theme.strong = TextAttributes(
            fontProperties: FontProperties(weight: .semibold)
        )

        theme.link.foregroundColor = link

        theme.h1 = TextAttributes(
            fontProperties: FontProperties(weight: .semibold, size: 16, scale: 2.0),
            foregroundColor: fg
        )
        theme.h2 = TextAttributes(
            fontProperties: FontProperties(weight: .semibold, size: 16, scale: 1.5),
            foregroundColor: fg
        )
        theme.h3 = TextAttributes(
            fontProperties: FontProperties(weight: .semibold, size: 16, scale: 1.25),
            foregroundColor: fg
        )
        theme.h4 = TextAttributes(
            fontProperties: FontProperties(weight: .semibold, size: 16, scale: 1.0),
            foregroundColor: fg
        )
        theme.h5 = TextAttributes(
            fontProperties: FontProperties(weight: .semibold, size: 16, scale: 0.875),
            foregroundColor: fg
        )
        theme.h6 = TextAttributes(
            fontProperties: FontProperties(weight: .semibold, size: 16, scale: 0.85),
            foregroundColor: tertiary
        )

        theme.paragraph = BlockStyleValues(
            margin: BlockMargin(top: .zero, bottom: .rem(1)) // 16pt at size 16
        )

        theme.blockquote = BlockStyleValues(
            margin: .em(top: 0, bottom: 1.0),
            leadingBarWidth: 3.2, // ≈ 0.2em at 16
            leadingBarColor: border
        )

        theme.codeBlock = BlockStyleValues(
            margin: .em(top: 0, bottom: 1.0),
            padding: .rem(top: 1, bottom: 1),
            backgroundColor: secondaryBg,
            borderColor: border,
            borderWidth: 0,
            cornerRadius: 6
        )

        theme.listItem = BlockStyleValues(
            margin: .em(top: 0.25, bottom: 0)
        )

        theme.taskListMarker = TaskListMarkerValues(
            checkedSymbol: "☑",
            uncheckedSymbol: "☐",
            checkedColor: checkbox,
            uncheckedColor: checkbox
        )

        theme.table = TableStyleValues(
            borderColor: border,
            borderWidth: 1,
            headerBackground: .white,
            rowBackground: .white,
            alternateRowBackground: secondaryBg,
            cellPadding: RelativeSize(value: 0.4, unit: .em)
        )

        theme.thematicBreak = BlockStyleValues(
            margin: BlockMargin(top: .rem(1.5), bottom: .rem(1.5)),
            borderColor: divider,
            borderWidth: 1
        )

        theme.headingMargins = [
            1: BlockMargin(top: .rem(1.5), bottom: .rem(1)),
            2: BlockMargin(top: .rem(1.5), bottom: .rem(1)),
            3: BlockMargin(top: .rem(1.5), bottom: .rem(1)),
            4: BlockMargin(top: .rem(1.5), bottom: .rem(1)),
            5: BlockMargin(top: .rem(1.5), bottom: .rem(1)),
            6: BlockMargin(top: .rem(1.5), bottom: .rem(1)),
        ]

        return theme
    }()

    /// A DocC-inspired theme (light palette from MarkdownUI `Theme.docC`).
    public static let docC: MarkdownTheme = {
        var theme = MarkdownTheme.basic

        let fg = RGBAColor(hex: 0x1D1D1F)
        let link = RGBAColor(hex: 0x0066CC)
        let codeBg = RGBAColor(hex: 0xF5F5F7)
        let asideBg = RGBAColor(hex: 0xF5F5F7)
        let asideBorder = RGBAColor(hex: 0x696969)
        let grid = RGBAColor(hex: 0xD2D2D7)

        theme.text.foregroundColor = fg
        theme.link.foregroundColor = link

        theme.code = TextAttributes(
            fontProperties: FontProperties(
                familyVariant: .monospaced,
                size: FontProperties.defaultSize,
                scale: 0.88235
            ),
            backgroundColor: codeBg
        )

        // DocC heading scales relative to body (~17 on Apple platforms)
        theme.h1 = TextAttributes(
            fontProperties: FontProperties(weight: .semibold, scale: 2.0),
            foregroundColor: fg
        )
        theme.h2 = TextAttributes(
            fontProperties: FontProperties(weight: .semibold, scale: 1.88235),
            foregroundColor: fg
        )
        theme.h3 = TextAttributes(
            fontProperties: FontProperties(weight: .semibold, scale: 1.64706),
            foregroundColor: fg
        )
        theme.h4 = TextAttributes(
            fontProperties: FontProperties(weight: .semibold, scale: 1.41176),
            foregroundColor: fg
        )
        theme.h5 = TextAttributes(
            fontProperties: FontProperties(weight: .semibold, scale: 1.29412),
            foregroundColor: fg
        )
        theme.h6 = TextAttributes(
            fontProperties: FontProperties(weight: .semibold, scale: 1.0),
            foregroundColor: fg
        )

        theme.paragraph = BlockStyleValues(
            margin: .em(top: 0.8, bottom: 0)
        )

        theme.codeBlock = BlockStyleValues(
            margin: .em(top: 0.8, bottom: 0),
            padding: .em(top: 0.5, bottom: 0.5),
            backgroundColor: codeBg,
            cornerRadius: 15
        )

        theme.blockquote = BlockStyleValues(
            margin: .em(top: 1.6, bottom: 0),
            padding: .rem(top: 0.94, bottom: 0.94),
            backgroundColor: asideBg,
            borderColor: asideBorder,
            borderWidth: 1,
            cornerRadius: 15,
            leadingBarWidth: 0
        )

        theme.listItem = BlockStyleValues(
            margin: .em(top: 0.8, bottom: 0)
        )

        theme.table = TableStyleValues(
            borderColor: grid,
            borderWidth: 1,
            cellPadding: .rem(0.58824)
        )

        theme.thematicBreak = BlockStyleValues(
            margin: .em(top: 2.35, bottom: 2.35),
            borderColor: grid,
            borderWidth: 1
        )

        theme.headingMargins = [
            1: .em(top: 0.8, bottom: 0),
            2: .em(top: 1.6, bottom: 0),
            3: .em(top: 1.6, bottom: 0),
            4: .em(top: 1.6, bottom: 0),
            5: .em(top: 1.6, bottom: 0),
            6: .em(top: 1.6, bottom: 0),
        ]

        return theme
    }()
}

