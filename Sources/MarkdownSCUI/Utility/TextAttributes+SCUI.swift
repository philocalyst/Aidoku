//
//  TextAttributes+SCUI.swift
//  MarkdownSCUI
//
//  Maps MarkdownCore pure text attributes onto SwiftCrossUI fonts / colors.
//

import Foundation
import MarkdownCore
import SwiftCrossUI

// MARK: - Color bridge

extension RGBAColor {
    /// SwiftCrossUI `Color` equivalent of this sRGB value.
    public var scuiColor: Color {
        Color(red: red, green: green, blue: blue, opacity: alpha)
    }
}

// MARK: - Font bridge

extension FontWeight {
    /// Map the CSS-like numeric scale onto SCUI `Font.Weight`.
    public var scuiWeight: Font.Weight {
        switch value {
        case ...150: return .ultraLight
        case ...250: return .thin
        case ...350: return .light
        case ...450: return .regular
        case ...550: return .medium
        case ...650: return .semibold
        case ...750: return .bold
        case ...850: return .heavy
        default: return .black
        }
    }
}

extension FontProperties {
    /// Whether this font should render with a monospaced face.
    public var isMonospaced: Bool {
        if familyVariant == .monospaced { return true }
        if case .system(.monospaced) = family { return true }
        return false
    }

    public var isItalic: Bool { style == .italic }

    /// Resolve a concrete SCUI `Font`.
    public func resolvedFont(basePointSize: Double? = nil) -> Font {
        let size = basePointSize.map { $0 * scale } ?? scaledSize
        var font = Font.system(size: size, weight: weight.scuiWeight)
        if isItalic {
            font = font.italic()
        }
        if isMonospaced {
            font = font.monospaced()
        }
        return font
    }
}

extension TextAttributes {
    /// Resolve a concrete SCUI `Font` from these attributes.
    public func resolvedFont(basePointSize: Double? = nil) -> Font {
        fontProperties.resolvedFont(basePointSize: basePointSize)
    }

    public var isMonospaced: Bool { fontProperties.isMonospaced }
    public var isItalic: Bool { fontProperties.isItalic }
    public var isStrikethrough: Bool { strikethrough != nil }

    /// Convenience: non-nil when weight is stronger than regular (for dump tags).
    public var hasStrongWeight: Bool { fontProperties.weight.value >= 600 }

    public var scuiForegroundColor: Color? { foregroundColor?.scuiColor }
    public var scuiBackgroundColor: Color? { backgroundColor?.scuiColor }
}

// MARK: - Spacing bridge

extension RelativeSize {
    /// Resolve to integer points for SCUI padding APIs.
    public func scuiPoints(relativeTo font: FontProperties = .init()) -> Int {
        Int(points(relativeTo: font).rounded())
    }
}

extension BlockMargin {
    /// Top / bottom integer padding for SCUI.
    public func scuiEdgeInsets(relativeTo font: FontProperties = .init()) -> (top: Int, bottom: Int) {
        (top.scuiPoints(relativeTo: font), bottom.scuiPoints(relativeTo: font))
    }
}

extension BlockStyleValues {
    /// Outer block padding from margin only (leading bar is drawn separately).
    public func scuiBlockPadding(relativeTo font: FontProperties = .init()) -> EdgeInsets {
        let m = margin.scuiEdgeInsets(relativeTo: font)
        return EdgeInsets(top: m.top, bottom: m.bottom, leading: 0, trailing: 0)
    }
}
