//
//  MangaGridItem.swift
//  AidokuAppUI
//

import AidokuDomain
import SwiftCrossUI

/// Cover cell with bottom title overlay — parity with classic MangaGridItem.
public struct MangaGridItem: View {
    public var title: String
    public var coverURL: String?
    public var bookmarked: Bool
    public var unreadCount: Int?
    public var downloadedBadge: Bool

    @Environment(\.aidokuTheme) private var theme

    public init(
        title: String,
        coverURL: String? = nil,
        bookmarked: Bool = false,
        unreadCount: Int? = nil,
        downloadedBadge: Bool = false
    ) {
        self.title = title
        self.coverURL = coverURL
        self.bookmarked = bookmarked
        self.unreadCount = unreadCount
        self.downloadedBadge = downloadedBadge
    }

    public init(entry: LibraryEntry, showUnread: Bool = true) {
        self.title = entry.manga.title
        self.coverURL = entry.manga.coverURL
        self.bookmarked = false
        self.unreadCount = showUnread && entry.unreadCount > 0 ? entry.unreadCount : nil
        self.downloadedBadge = false
    }

    public init(manga: MangaDTO, bookmarked: Bool = false) {
        self.title = manga.title
        self.coverURL = manga.coverURL
        self.bookmarked = bookmarked
        self.unreadCount = nil
        self.downloadedBadge = false
    }

    public var body: some View {
        ZStack(alignment: .bottomLeading) {
            MangaCoverView(coverURL: coverURL, bookmarked: bookmarked)

            // Bottom gradient substitute + title
            VStack(alignment: .leading, spacing: 2) {
                Spacer(minLength: 0)
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.white)
                    .lineLimit(2)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.black.opacity(0.55))
            }
            .cornerRadius(theme.coverCornerRadius)

            if let unreadCount {
                VStack {
                    HStack {
                        Spacer(minLength: 0)
                        BadgeView(text: "\(unreadCount)", style: .accent)
                            .padding(6)
                    }
                    Spacer(minLength: 0)
                }
            } else if downloadedBadge {
                VStack {
                    HStack {
                        Spacer(minLength: 0)
                        BadgeView(text: "↓", style: .neutral)
                            .padding(6)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }
}
