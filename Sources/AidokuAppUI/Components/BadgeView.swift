//
//  BadgeView.swift
//  AidokuAppUI
//

import SwiftCrossUI

public struct BadgeView: View {
    public enum Style: Sendable {
        case accent
        case neutral
        case danger
        case success
    }

    public var text: String
    public var style: Style

    @Environment(\.aidokuTheme) private var theme

    public init(text: String, style: Style = .accent) {
        self.text = text
        self.style = style
    }

    public var body: some View {
        Text(text)
            .font(theme.badgeFont)
            .foregroundColor(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(backgroundColor)
            .cornerRadius(theme.badgeCornerRadius)
    }

    private var backgroundColor: Color {
        switch style {
        case .accent: theme.accent
        case .neutral: theme.secondaryLabel
        case .danger: theme.danger
        case .success: theme.success
        }
    }
}

/// Dual unread / downloaded badge stack (classic DoubleBadgeView parity).
public struct DoubleBadgeView: View {
    public var unread: Int?
    public var downloaded: Bool

    public init(unread: Int?, downloaded: Bool = false) {
        self.unread = unread
        self.downloaded = downloaded
    }

    public var body: some View {
        HStack(spacing: 4) {
            if let unread, unread > 0 {
                BadgeView(text: "\(unread)", style: .accent)
            }
            if downloaded {
                BadgeView(text: "↓", style: .neutral)
            }
        }
    }
}
