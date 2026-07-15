//
//  FontProperties.swift
//  MarkdownCore
//
//  Ported (values only, no SwiftUI) from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// Platform-agnostic font weight (CSS-like numeric scale).
public struct FontWeight: Hashable, Sendable, Codable {
    public var value: Double

    public init(_ value: Double) {
        self.value = value
    }

    public static let ultraLight = FontWeight(100)
    public static let thin = FontWeight(200)
    public static let light = FontWeight(300)
    public static let regular = FontWeight(400)
    public static let medium = FontWeight(500)
    public static let semibold = FontWeight(600)
    public static let bold = FontWeight(700)
    public static let heavy = FontWeight(800)
    public static let black = FontWeight(900)
}

/// Platform-agnostic font design.
public enum FontDesign: Hashable, Sendable, Codable {
    case `default`
    case serif
    case rounded
    case monospaced
}

/// Platform-agnostic font width.
public enum FontWidth: Hashable, Sendable, Codable {
    case compressed
    case condensed
    case standard
    case expanded
}

/// The characteristics of a font.
public struct FontProperties: Hashable, Sendable, Codable {
    /// The font family.
    public enum Family: Hashable, Sendable, Codable {
        /// The system font family with an optional design.
        case system(FontDesign = .default)
        /// A custom font family with the given name.
        case custom(String)
    }

    /// The font family variant.
    public enum FamilyVariant: Hashable, Sendable, Codable {
        /// No variant. Use the current font family.
        case normal
        /// A fixed-width font from the current family, if available.
        case monospaced
    }

    /// The font caps variant.
    public enum CapsVariant: Hashable, Sendable, Codable {
        case normal
        case smallCaps
        case lowercaseSmallCaps
        case uppercaseSmallCaps
    }

    /// The font digit variant.
    public enum DigitVariant: Hashable, Sendable, Codable {
        case normal
        case monospaced
    }

    /// The font style.
    public enum Style: Hashable, Sendable, Codable {
        case normal
        case italic
    }

    /// A platform-dependent default font size.
    public static var defaultSize: Double {
        #if os(macOS)
        return 13
        #elseif os(iOS)
        return 17
        #elseif os(tvOS)
        return 29
        #elseif os(watchOS)
        return 16
        #else
        return 16
        #endif
    }

    /// A platform-dependent default font weight.
    public static var defaultWeight: FontWeight {
        #if os(tvOS)
        return .medium
        #else
        return .regular
        #endif
    }

    public var family: Family
    public var familyVariant: FamilyVariant
    public var capsVariant: CapsVariant
    public var digitVariant: DigitVariant
    public var style: Style
    public var weight: FontWeight
    public var width: FontWidth
    public var size: Double
    public var scale: Double

    /// The scaled font size.
    public var scaledSize: Double {
        (size * scale).rounded()
    }

    public init(
        family: Family = .system(),
        familyVariant: FamilyVariant = .normal,
        capsVariant: CapsVariant = .normal,
        digitVariant: DigitVariant = .normal,
        style: Style = .normal,
        weight: FontWeight = Self.defaultWeight,
        width: FontWidth = .standard,
        size: Double = Self.defaultSize,
        scale: Double = 1
    ) {
        self.family = family
        self.familyVariant = familyVariant
        self.capsVariant = capsVariant
        self.digitVariant = digitVariant
        self.style = style
        self.weight = weight
        self.width = width
        self.size = size
        self.scale = scale
    }

    /// Returns a copy with the given scale multiplied into the existing scale.
    public func scaled(by factor: Double) -> FontProperties {
        var copy = self
        copy.scale *= factor
        return copy
    }

    /// Returns a copy with an absolute size.
    public func withSize(_ size: Double) -> FontProperties {
        var copy = self
        copy.size = size
        return copy
    }

    /// Returns a copy with a relative size (em of current size).
    public func withRelativeSize(_ relative: RelativeSize) -> FontProperties {
        var copy = self
        switch relative.unit {
        case .em:
            copy.scale *= relative.value
        case .rem:
            copy.size = FontProperties.defaultSize * relative.value
            copy.scale = 1
        }
        return copy
    }

    /// Layers `other` on top of this value for nested Markdown inline styles.
    ///
    /// - Italic / monospaced / small-caps / digit variants accumulate.
    /// - Explicit non-default family, weight, width, and size from `other` win.
    /// - Scale multiplies (so a `0.94` code scale shrinks the current size).
    public func merging(_ other: FontProperties) -> FontProperties {
        var copy = self

        switch other.family {
        case .system(let design) where design != .default:
            copy.family = other.family
        case .custom:
            copy.family = other.family
        case .system:
            break
        }

        if other.familyVariant != .normal {
            copy.familyVariant = other.familyVariant
        }
        if other.capsVariant != .normal {
            copy.capsVariant = other.capsVariant
        }
        if other.digitVariant != .normal {
            copy.digitVariant = other.digitVariant
        }
        if other.style == .italic {
            copy.style = .italic
        }
        if other.weight != FontProperties.defaultWeight {
            copy.weight = other.weight
        }
        if other.width != .standard {
            copy.width = other.width
        }
        if other.size != FontProperties.defaultSize {
            copy.size = other.size
        }
        copy.scale *= other.scale
        return copy
    }
}
