//
//  MangaGrid.swift
//  AidokuAppUI
//

import AidokuDomain
import SwiftCrossUI

/// Simple multi-column cover grid (SCUI has no LazyVGrid).
public struct MangaGrid<Item: Identifiable, Cell: View>: View {
    public var items: [Item]
    public var columns: Int
    public var spacing: Int
    public var cell: (Item) -> Cell

    @Environment(\.aidokuTheme) private var theme
    @Environment(\.deviceClass) private var deviceClass

    public init(
        items: [Item],
        columns: Int? = nil,
        spacing: Int? = nil,
        @ViewBuilder cell: @escaping (Item) -> Cell
    ) {
        self.items = items
        self.columns = columns ?? 0
        self.spacing = spacing ?? 0
        self.cell = cell
    }

    private var resolvedColumns: Int {
        if columns > 0 { return columns }
        switch deviceClass {
        case .phone: return 3
        case .tablet: return 5
        case .desktop: return 6
        default: return 4
        }
    }

    private var resolvedSpacing: Int {
        spacing > 0 ? spacing : theme.gridSpacing
    }

    public var body: some View {
        let cols = max(1, resolvedColumns)
        let rows = chunked(items, size: cols)
        VStack(alignment: .leading, spacing: resolvedSpacing) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: resolvedSpacing) {
                    ForEach(row, id: \.id) { item in
                        cell(item)
                            .frame(maxWidth: .infinity)
                    }
                    // Pad incomplete rows so cells keep equal width.
                    if row.count < cols {
                        ForEach(0..<(cols - row.count), id: \.self) { _ in
                            Color.clear.frame(maxWidth: .infinity)
                        }
                    }
                }
            }
        }
    }

    private func chunked<T>(_ array: [T], size: Int) -> [[T]] {
        guard size > 0, !array.isEmpty else { return [] }
        var result: [[T]] = []
        var index = 0
        while index < array.count {
            let end = min(index + size, array.count)
            result.append(Array(array[index..<end]))
            index = end
        }
        return result
    }
}
