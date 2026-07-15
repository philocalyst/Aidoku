//
//  ProgressRing.swift
//  AidokuAppUI
//

import SwiftCrossUI

/// Lightweight circular-ish progress indicator using SCUI ProgressView + label.
public struct ProgressRing: View {
    public var progress: Double

    @Environment(\.aidokuTheme) private var theme

    public init(progress: Double) {
        self.progress = min(1, max(0, progress))
    }

    public var body: some View {
        ZStack {
            theme.chipFill
            ProgressView(value: progress)
                .frame(maxWidth: .infinity)
        }
        .frame(width: 18, height: 18)
        .cornerRadius(9)
    }
}
