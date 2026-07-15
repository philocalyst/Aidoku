//
//  HomeGridView.swift
//  AidokuAppUI
//

import AidokuDomain
import SwiftCrossUI

public struct HomeGridView: View {
    public var title: String?
    public var entries: [MangaDTO]
    @Binding public var path: NavigationPath

    @Environment(\.aidokuTheme) private var theme

    public init(title: String?, entries: [MangaDTO], path: Binding<NavigationPath>) {
        self.title = title
        self.entries = entries
        self._path = path
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title { TitleView(title: title) }
            MangaGrid(items: entries) { manga in
                VStack(spacing: 6) {
                    MangaGridItem(manga: manga)
                    Button(manga.title) {
                        path.append(Route.manga(manga.id))
                    }
                }
            }
            .padding(.horizontal, theme.contentPadding)
        }
    }
}
