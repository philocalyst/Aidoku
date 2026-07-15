//
//  EmptyStateView.swift
//  AidokuAppUI
//

import SwiftCrossUI

public struct EmptyStateView: View {
    public var title: String
    public var systemSymbol: String
    public var description: String?
    public var actionTitle: String?
    public var action: (@MainActor @Sendable () -> Void)?

    @Environment(\.aidokuTheme) private var theme

    public init(
        title: String,
        systemSymbol: String = "○",
        description: String? = nil,
        actionTitle: String? = nil,
        action: (@MainActor @Sendable () -> Void)? = nil
    ) {
        self.title = title
        self.systemSymbol = systemSymbol
        self.description = description
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        ContentUnavailableView {
            VStack(spacing: 6) {
                Text(systemSymbol)
                    .font(.largeTitle)
                Text(title)
                    .font(theme.headlineFont)
            }
        } description: {
            if let description {
                Text(description)
                    .multilineTextAlignment(.center)
            }
        } actions: {
            if let actionTitle, let action {
                Button(actionTitle, action: action)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
