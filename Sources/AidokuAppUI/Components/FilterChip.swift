//
//  FilterChip.swift
//  AidokuAppUI
//

import SwiftCrossUI

public struct FilterChip: View {
    public var title: String
    public var isSelected: Bool
    public var action: @MainActor @Sendable () -> Void

    @Environment(\.aidokuTheme) private var theme

    public init(
        title: String,
        isSelected: Bool = false,
        action: @escaping @MainActor @Sendable () -> Void = {}
    ) {
        self.title = title
        self.isSelected = isSelected
        self.action = action
    }

    public var body: some View {
        Button(title) {
            action()
        }
        .foregroundColor(isSelected ? .white : theme.accent)
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(isSelected ? theme.accent : theme.chipFill)
        .cornerRadius(theme.chipCornerRadius)
    }
}

public struct FilterChipBar: View {
    public var titles: [String]
    public var selected: Set<String>
    public var onToggle: @MainActor @Sendable (String) -> Void

    @Environment(\.aidokuTheme) private var theme

    public init(
        titles: [String],
        selected: Set<String> = [],
        onToggle: @escaping @MainActor @Sendable (String) -> Void = { _ in }
    ) {
        self.titles = titles
        self.selected = selected
        self.onToggle = onToggle
    }

    public var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(titles, id: \.self) { title in
                    FilterChip(
                        title: title,
                        isSelected: selected.contains(title),
                        action: { onToggle(title) }
                    )
                }
            }
            .padding(.horizontal, theme.contentPadding)
            .padding(.vertical, 6)
        }
    }
}
