//
//  FilterSheetView.swift
//  AidokuAppUI
//

import SwiftCrossUI

public struct FilterSheetView: View {
    public var filters: [FilterDescriptor]
    @Binding public var state: FilterState
    public var onApply: @MainActor @Sendable () -> Void
    public var onReset: @MainActor @Sendable () -> Void

    @Environment(\.aidokuTheme) private var theme

    public init(
        filters: [FilterDescriptor],
        state: Binding<FilterState>,
        onApply: @escaping @MainActor @Sendable () -> Void = {},
        onReset: @escaping @MainActor @Sendable () -> Void = {}
    ) {
        self.filters = filters
        self._state = state
        self.onApply = onApply
        self.onReset = onReset
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Filters")
                    .font(.title2)
                Spacer(minLength: 8)
                if state.activeCount > 0 {
                    BadgeView(text: "\(state.activeCount)")
                }
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(filters, id: \.id) { filter in
                        filterBlock(filter)
                    }
                }
            }

            HStack {
                Button("Reset") {
                    state = FilterState()
                    onReset()
                }
                Spacer(minLength: 8)
                Button("Apply") {
                    onApply()
                }
            }
        }
        .padding(theme.contentPadding)
        .frame(minWidth: 320, minHeight: 280)
    }

    @ViewBuilder
    private func filterBlock(_ filter: FilterDescriptor) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(filter.name)
                .font(theme.headlineFont)

            switch filter.kind {
            case .check:
                Button(state.enabledChecks.contains(filter.id) ? "✓ \(filter.name)" : "○ \(filter.name)") {
                    var next = state
                    if next.enabledChecks.contains(filter.id) {
                        next.enabledChecks.remove(filter.id)
                    } else {
                        next.enabledChecks.insert(filter.id)
                    }
                    state = next
                }

            case .select:
                let filterID = filter.id
                let selection = Binding<String?>(
                    get: { state.selectedValues[filterID] },
                    set: { newValue in
                        var next = state
                        next.selectedValues[filterID] = newValue
                        state = next
                    }
                )
                Picker(of: filter.options, selection: selection)

            case .multiSelect:
                ForEach(filter.options, id: \.self) { option in
                    let selected = state.multiSelected[filter.id, default: []].contains(option)
                    Button((selected ? "✓ " : "○ ") + option) {
                        var next = state
                        var set = next.multiSelected[filter.id, default: []]
                        if selected { set.remove(option) } else { set.insert(option) }
                        next.multiSelected[filter.id] = set
                        state = next
                    }
                }

            case .sort:
                ForEach(filter.options, id: \.self) { option in
                    Button((state.sortKey == option ? "● " : "○ ") + option) {
                        var next = state
                        next.sortKey = option
                        state = next
                    }
                }
                Toggle("Ascending", isOn: Binding(
                    get: { state.sortAscending },
                    set: { newValue in
                        var next = state
                        next.sortAscending = newValue
                        state = next
                    }
                ))
            }
        }
    }
}
