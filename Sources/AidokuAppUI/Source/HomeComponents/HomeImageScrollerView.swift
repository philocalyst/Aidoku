//
//  HomeImageScrollerView.swift
//  AidokuAppUI
//

import AidokuDomain
import SwiftCrossUI

public struct HomeImageScrollerView: View {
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
                HStack(spacing: theme.gridSpacing) {
                    ForEach(entries, id: \.id) { manga in
                        Button(manga.title) {
                            path.append(Route.manga(manga.id))
                        }
                        .background(
                            MangaCoverView(coverURL: manga.coverURL, width: 140, height: 90)
                        )
                        .frame(width: 140, height: 90)
                    }
                }
                .padding(.horizontal, theme.contentPadding)
            }
        }
    }
}
