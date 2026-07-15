//
//  TextAttributes.swift
//  MarkdownCore
//
//  Pure data attributes for Markdown text styling (no SwiftUI AttributeContainer).
//

import Foundation

/// A line decoration style (underline / strikethrough).
public struct TextDecoration: Hashable, Sendable, Codable {
    public enum Style: Hashable, Sendable, Codable {
        case single
        case double
        case thick
        case dashed
        case dotted
    }

    public var style: Style
    public var color: RGBAColor?

    public init(style: Style = .single, color: RGBAColor? = nil) {
        self.style = style
        self.color = color
    }

    public static let single = TextDecoration(style: .single)
}

/// Pure, platform-agnostic text attributes used by Markdown themes and renderers.
///
/// This is the data-only analogue of MarkdownUI's `AttributeContainer` / text-style stack.
/// SCUI (or any other renderer) maps these values onto its own text primitives.
public struct TextAttributes: Hashable, Sendable, Codable {
    public var fontProperties: FontProperties
    public var foregroundColor: RGBAColor?
    public var backgroundColor: RGBAColor?
    public var strikethrough: TextDecoration?
    public var underline: TextDecoration?
    public var kerning: Double?
    public var tracking: Double?
    public var baselineOffset: Double?

    public init(
        fontProperties: FontProperties = .init(),
        foregroundColor: RGBAColor? = nil,
        backgroundColor: RGBAColor? = nil,
        strikethrough: TextDecoration? = nil,
        underline: TextDecoration? = nil,
        kerning: Double? = nil,
        tracking: Double? = nil,
        baselineOffset: Double? = nil
    ) {
        self.fontProperties = fontProperties
        self.foregroundColor = foregroundColor
        self.backgroundColor = backgroundColor
        self.strikethrough = strikethrough
        self.underline = underline
        self.kerning = kerning
        self.tracking = tracking
        self.baselineOffset = baselineOffset
    }

    /// Merges `other` on top of `self`, preferring non-`nil` values from `other`
    /// and combining font properties for nested inline styles.
    public func merging(_ other: TextAttributes) -> TextAttributes {
        TextAttributes(
            fontProperties: fontProperties.merging(other.fontProperties),
            foregroundColor: other.foregroundColor ?? foregroundColor,
            backgroundColor: other.backgroundColor ?? backgroundColor,
            strikethrough: other.strikethrough ?? strikethrough,
            underline: other.underline ?? underline,
            kerning: other.kerning ?? kerning,
            tracking: other.tracking ?? tracking,
            baselineOffset: other.baselineOffset ?? baselineOffset
        )
    }

    /// Returns a copy with updated font properties.
    public func withFont(_ transform: (FontProperties) -> FontProperties) -> TextAttributes {
        var copy = self
        copy.fontProperties = transform(fontProperties)
        return copy
    }
}
