//
//  BlockSpacing.swift
//  MarkdownCore
//
//  Pure data values describing spacing around Markdown blocks.
//

import Foundation

/// Margin / padding expressed with optional relative sizes.
public struct BlockMargin: Hashable, Sendable, Codable {
    public var top: RelativeSize
    public var bottom: RelativeSize

    public init(top: RelativeSize = .zero, bottom: RelativeSize = .zero) {
        self.top = top
        self.bottom = bottom
    }

    public static let zero = BlockMargin()

    public static func em(top: Double = 0, bottom: Double = 0) -> BlockMargin {
        BlockMargin(top: .em(top), bottom: .em(bottom))
    }

    public static func rem(top: Double = 0, bottom: Double = 0) -> BlockMargin {
        BlockMargin(top: .rem(top), bottom: .rem(bottom))
    }
}

/// Layout / chrome values for a block type (data only — no ViewBuilder).
public struct BlockStyleValues: Hashable, Sendable, Codable {
    public var margin: BlockMargin
    public var padding: BlockMargin
    public var backgroundColor: RGBAColor?
    public var borderColor: RGBAColor?
    public var borderWidth: Double
    public var cornerRadius: Double
    /// Leading accent bar width (e.g. blockquotes). Zero means none.
    public var leadingBarWidth: Double
    public var leadingBarColor: RGBAColor?

    public init(
        margin: BlockMargin = .zero,
        padding: BlockMargin = .zero,
        backgroundColor: RGBAColor? = nil,
        borderColor: RGBAColor? = nil,
        borderWidth: Double = 0,
        cornerRadius: Double = 0,
        leadingBarWidth: Double = 0,
        leadingBarColor: RGBAColor? = nil
    ) {
        self.margin = margin
        self.padding = padding
        self.backgroundColor = backgroundColor
        self.borderColor = borderColor
        self.borderWidth = borderWidth
        self.cornerRadius = cornerRadius
        self.leadingBarWidth = leadingBarWidth
        self.leadingBarColor = leadingBarColor
    }
}

/// Values controlling list marker appearance.
public struct ListMarkerValues: Hashable, Sendable, Codable {
    public enum BulletStyle: Hashable, Sendable, Codable {
        case disc
        case circle
        case square
        case dash
    }

    public enum NumberStyle: Hashable, Sendable, Codable {
        case decimal
        case lowerRoman
        case upperRoman
        case lowerAlpha
        case upperAlpha
    }

    public var bullet: BulletStyle
    public var number: NumberStyle
    public var fontProperties: FontProperties?
    public var foregroundColor: RGBAColor?

    public init(
        bullet: BulletStyle = .disc,
        number: NumberStyle = .decimal,
        fontProperties: FontProperties? = nil,
        foregroundColor: RGBAColor? = nil
    ) {
        self.bullet = bullet
        self.number = number
        self.fontProperties = fontProperties
        self.foregroundColor = foregroundColor
    }
}

/// Values controlling task-list checkbox appearance.
public struct TaskListMarkerValues: Hashable, Sendable, Codable {
    public var checkedSymbol: String
    public var uncheckedSymbol: String
    public var checkedColor: RGBAColor?
    public var uncheckedColor: RGBAColor?

    public init(
        checkedSymbol: String = "☑",
        uncheckedSymbol: String = "☐",
        checkedColor: RGBAColor? = nil,
        uncheckedColor: RGBAColor? = nil
    ) {
        self.checkedSymbol = checkedSymbol
        self.uncheckedSymbol = uncheckedSymbol
        self.checkedColor = checkedColor
        self.uncheckedColor = uncheckedColor
    }
}

/// Values controlling table chrome.
public struct TableStyleValues: Hashable, Sendable, Codable {
    public var borderColor: RGBAColor?
    public var borderWidth: Double
    public var headerBackground: RGBAColor?
    public var rowBackground: RGBAColor?
    public var alternateRowBackground: RGBAColor?
    public var cellPadding: RelativeSize

    public init(
        borderColor: RGBAColor? = nil,
        borderWidth: Double = 1,
        headerBackground: RGBAColor? = nil,
        rowBackground: RGBAColor? = nil,
        alternateRowBackground: RGBAColor? = nil,
        cellPadding: RelativeSize = .em(0.5)
    ) {
        self.borderColor = borderColor
        self.borderWidth = borderWidth
        self.headerBackground = headerBackground
        self.rowBackground = rowBackground
        self.alternateRowBackground = alternateRowBackground
        self.cellPadding = cellPadding
    }
}
