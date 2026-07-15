//
//  SkeletonView.swift
//  AidokuAppUI
//

import SwiftCrossUI

/// Placeholder shimmer-style blocks used while content loads.
public struct SkeletonView: View {
    public var width: Double?
    public var height: Double
    public var cornerRadius: Int

    @Environment(\.aidokuTheme) private var theme

    public init(width: Double? = nil, height: Double = 16, cornerRadius: Int = 4) {
        self.width = width
        self.height = height
        self.cornerRadius = cornerRadius
    }

    public var body: some View {
        theme.placeholderFill
            .frame(width: width, height: height)
            .cornerRadius(cornerRadius)
    }
}

public struct SourceHomeSkeletonView: View {
    @Environment(\.aidokuTheme) private var theme

    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: theme.sectionSpacing) {
            SkeletonView(height: 22, cornerRadius: 4)
                .frame(maxWidth: 160)

            HStack(spacing: theme.gridSpacing) {
                ForEach(0..<3, id: \.self) { _ in
                    SkeletonView(height: 160, cornerRadius: theme.coverCornerRadius)
                        .frame(maxWidth: .infinity)
                        .aspectRatio(2.0 / 3.0, contentMode: .fit)
                }
            }

            SkeletonView(height: 22, cornerRadius: 4)
                .frame(maxWidth: 120)

            ForEach(0..<4, id: \.self) { _ in
                HStack(spacing: 12) {
                    SkeletonView(width: 48, height: 72, cornerRadius: theme.coverCornerRadius)
                    VStack(alignment: .leading, spacing: 6) {
                        SkeletonView(height: 14).frame(maxWidth: 180)
                        SkeletonView(height: 12).frame(maxWidth: 100)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(theme.contentPadding)
    }
}
