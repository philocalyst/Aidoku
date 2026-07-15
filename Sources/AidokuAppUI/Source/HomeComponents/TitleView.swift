//
//  TitleView.swift
//  AidokuAppUI
//

import SwiftCrossUI

public struct TitleView: View {
    public var title: String
    public var subtitle: String?

    @Environment(\.aidokuTheme) private var theme

    public init(title: String, subtitle: String? = nil) {
        self.title = title
        self.subtitle = subtitle
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(theme.headlineFont)
            if let subtitle {
                Text(subtitle)
                    .font(theme.captionFont)
                    .foregroundColor(theme.secondaryLabel)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, theme.contentPadding)
    }
}
