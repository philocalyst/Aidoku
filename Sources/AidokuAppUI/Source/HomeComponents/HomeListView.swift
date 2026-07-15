//
//  HomeListView.swift
//  AidokuAppUI
//

import AidokuDomain
import SwiftCrossUI

public struct HomeListView: View {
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
        VStack(alignment: .leading, spacing: 0) {
            if let title {
                TitleView(title: title)
                    .padding(.bottom, 8)
            }
            ForEach(entries, id: \.id) { manga in
                VStack(spacing: 0) {
                    HStack(spacing: 12) {
                        MangaCoverView(coverURL: manga.coverURL, width: 48, height: 72)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(manga.title)
                                .lineLimit(1)
                            if let author = manga.author {
                                Text(author)
                                    .font(theme.captionFont)
                                    .foregroundColor(theme.secondaryLabel)
                            }
                        }
                        Spacer(minLength: 0)
                        Button("Open") {
                            path.append(Route.manga(manga.id))
                        }
                    }
                    .padding(.horizontal, theme.contentPadding)
                    .padding(.vertical, 8)
                    Divider()
                }
            }
        }
    }
}
