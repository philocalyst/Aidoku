//
//  HomeBigScrollerView.swift
//  AidokuAppUI
//

import AidokuDomain
import SwiftCrossUI

public struct HomeBigScrollerView: View {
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
            if let title {
                TitleView(title: title)
            }
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: theme.gridSpacing) {
                    ForEach(entries, id: \.id) { manga in
                        HStack(alignment: .top, spacing: 12) {
                            MangaCoverView(coverURL: manga.coverURL, width: 110, height: 165)
                            VStack(alignment: .leading, spacing: 6) {
                                Text(manga.title)
                                    .font(theme.headlineFont)
                                    .lineLimit(2)
                                if let author = manga.author {
                                    Text(author)
                                        .font(theme.captionFont)
                                        .foregroundColor(theme.secondaryLabel)
                                }
                                if let description = manga.description {
                                    ExpandableMarkdownDescription(
                                        markdown: description,
                                        lineLimitCollapsed: 4
                                    )
                                }
                                Button("Open") {
                                    path.append(Route.manga(manga.id))
                                }
                            }
                            .frame(width: 200, alignment: .leading)
                        }
                        .padding(10)
                        .background(theme.cardBackground)
                        .cornerRadius(8)
                    }
                }
                .padding(.horizontal, theme.contentPadding)
            }
        }
    }
}
