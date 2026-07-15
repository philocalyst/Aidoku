//
//  HomeScrollerView.swift
//  AidokuAppUI
//

import AidokuDomain
import SwiftCrossUI

public struct HomeScrollerView: View {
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
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: theme.gridSpacing) {
                    ForEach(entries, id: \.id) { manga in
                        VStack(spacing: 6) {
                            MangaGridItem(manga: manga)
                                .frame(width: 110)
                            Button(manga.title) {
                                path.append(Route.manga(manga.id))
                            }
                            .frame(width: 110)
                        }
                    }
                }
                .padding(.horizontal, theme.contentPadding)
            }
        }
    }
}
