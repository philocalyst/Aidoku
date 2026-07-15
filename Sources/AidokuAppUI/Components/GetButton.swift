//
//  GetButton.swift
//  AidokuAppUI
//

import SwiftCrossUI

/// Install / Get control for external sources.
public struct GetButton: View {
    public var action: @MainActor @Sendable () async -> Bool

    @Environment(\.aidokuTheme) private var theme
    @State private var state: ButtonState = .idle

    private enum ButtonState: Equatable {
        case idle
        case loading
        case error
    }

    public init(action: @escaping @MainActor @Sendable () async -> Bool) {
        self.action = action
    }

    public var body: some View {
        Button(label) {
            Task { @MainActor in
                state = .loading
                let success = await action()
                state = success ? .idle : .error
            }
        }
        .disabled(state == .loading)
        .foregroundColor(state == .error ? theme.danger : theme.accent)
    }

    private var label: String {
        switch state {
        case .idle: "GET"
        case .loading: "…"
        case .error: "ERROR"
        }
    }
}
