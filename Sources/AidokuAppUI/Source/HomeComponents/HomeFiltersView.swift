//
//  HomeFiltersView.swift
//  AidokuAppUI
//

import SwiftCrossUI

public struct HomeFiltersView: View {
    public var title: String?
    public var filters: [String]
    public var selected: Set<String>
    public var onToggle: @MainActor @Sendable (String) -> Void

    public init(
        title: String?,
        filters: [String],
        selected: Set<String> = [],
        onToggle: @escaping @MainActor @Sendable (String) -> Void = { _ in }
    ) {
        self.title = title
        self.filters = filters
        self.selected = selected
        self.onToggle = onToggle
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                TitleView(title: title)
            }
            FilterChipBar(titles: filters, selected: selected, onToggle: onToggle)
        }
    }
}
