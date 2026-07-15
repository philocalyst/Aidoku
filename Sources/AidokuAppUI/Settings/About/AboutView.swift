//
//  AboutView.swift
//  AidokuAppUI
//

import SwiftCrossUI

public struct AboutView: View {
    @Environment(\.aidokuTheme) private var theme

    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("About")
                .font(.title)
                .foregroundColor(theme.accent)

            HStack(spacing: 14) {
                ZStack {
                    theme.accent.opacity(0.15)
                    Text("読")
                        .font(.largeTitle)
                        .foregroundColor(theme.accent)
                }
                .frame(width: 72, height: 72)
                .cornerRadius(16)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Aidoku")
                        .font(.title2)
                    Text("SwiftCrossUI shell")
                        .foregroundColor(theme.secondaryLabel)
                    Text("Version 0.0.1 (SCUI Phase)")
                        .font(theme.captionFont)
                        .foregroundColor(theme.secondaryLabel)
                }
            }

            Text("Free and open source manga reader. This build uses the cross-platform SwiftCrossUI shell (macOS, Linux, Windows via DefaultBackend) with AidokuServices composition.")
                .foregroundColor(theme.secondaryLabel)

            Divider()

            Text("Credits")
                .font(theme.headlineFont)
            Text("Skitty and contributors")
                .foregroundColor(theme.secondaryLabel)

            Spacer(minLength: 0)
        }
        .padding(theme.contentPadding)
    }
}
