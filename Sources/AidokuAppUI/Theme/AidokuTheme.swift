//
//  AidokuTheme.swift
//  AidokuAppUI
//

import SwiftCrossUI

/// Shared visual tokens so SCUI surfaces match classic Aidoku (pink accent, 2:3 covers).
public struct AidokuTheme: Sendable, Equatable {
    public var accent: Color
    public var secondaryLabel: Color
    public var tertiaryLabel: Color
    public var placeholderFill: Color
    public var chipFill: Color
    public var separator: Color
    public var cardBackground: Color
    public var danger: Color
    public var success: Color

    public var coverCornerRadius: Int
    public var chipCornerRadius: Int
    public var badgeCornerRadius: Int
    public var gridSpacing: Int
    public var sectionSpacing: Int
    public var contentPadding: Int
    public var rowVerticalPadding: Int

    public var coverAspectWidth: Double
    public var coverAspectHeight: Double

    public var titleFont: Font
    public var headlineFont: Font
    public var bodyFont: Font
    public var captionFont: Font
    public var badgeFont: Font

    public init(
        accent: Color = .pink,
        secondaryLabel: Color = .gray,
        tertiaryLabel: Color = Color(white: 0.6),
        placeholderFill: Color = Color(white: 0.85),
        chipFill: Color = Color(white: 0.92),
        separator: Color = Color.adaptive(
            light: Color(white: 0.0, opacity: 0.1),
            dark: Color(white: 1.0, opacity: 0.1)
        ),
        cardBackground: Color = Color.adaptive(
            light: Color(white: 0.97),
            dark: Color(white: 0.15)
        ),
        danger: Color = .red,
        success: Color = .green,
        coverCornerRadius: Int = 5,
        chipCornerRadius: Int = 14,
        badgeCornerRadius: Int = 10,
        gridSpacing: Int = 10,
        sectionSpacing: Int = 16,
        contentPadding: Int = 16,
        rowVerticalPadding: Int = 8,
        coverAspectWidth: Double = 2,
        coverAspectHeight: Double = 3,
        titleFont: Font = .title,
        headlineFont: Font = .headline,
        bodyFont: Font = .body,
        captionFont: Font = .caption,
        badgeFont: Font = .system(size: 11, weight: .bold)
    ) {
        self.accent = accent
        self.secondaryLabel = secondaryLabel
        self.tertiaryLabel = tertiaryLabel
        self.placeholderFill = placeholderFill
        self.chipFill = chipFill
        self.separator = separator
        self.cardBackground = cardBackground
        self.danger = danger
        self.success = success
        self.coverCornerRadius = coverCornerRadius
        self.chipCornerRadius = chipCornerRadius
        self.badgeCornerRadius = badgeCornerRadius
        self.gridSpacing = gridSpacing
        self.sectionSpacing = sectionSpacing
        self.contentPadding = contentPadding
        self.rowVerticalPadding = rowVerticalPadding
        self.coverAspectWidth = coverAspectWidth
        self.coverAspectHeight = coverAspectHeight
        self.titleFont = titleFont
        self.headlineFont = headlineFont
        self.bodyFont = bodyFont
        self.captionFont = captionFont
        self.badgeFont = badgeFont
    }

    public static let `default` = AidokuTheme()

    public var coverAspectRatio: Double {
        coverAspectWidth / coverAspectHeight
    }
}

// MARK: - Environment

private enum AidokuThemeKey: EnvironmentKey {
    static let defaultValue = AidokuTheme.default
}

extension EnvironmentValues {
    public var aidokuTheme: AidokuTheme {
        get { self[AidokuThemeKey.self] }
        set { self[AidokuThemeKey.self] = newValue }
    }
}

extension View {
    public func aidokuTheme(_ theme: AidokuTheme) -> some View {
        environment(\.aidokuTheme, theme)
    }
}
