//
//  LibraryView.swift
//  AidokuAppUI
//

import AidokuDomain
import SwiftCrossUI

public struct LibraryView: View {
    public var services: AppServices
    @Binding public var path: NavigationPath

    @State private var model: LibraryViewModel
    @Environment(\.aidokuTheme) private var theme

    public init(services: AppServices, path: Binding<NavigationPath>) {
        self.services = services
        self._path = path
        self._model = State(wrappedValue: LibraryViewModel(
            service: services.library,
            settings: services.settings
        ))
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            categoryBar
            searchField
            content
        }
        .task {
            await model.load()
        }
    }

    private var header: some View {
        HStack {
            Text("Library")
                .font(.largeTitle)
                .foregroundColor(theme.accent)
            Spacer(minLength: 8)
            Button(model.usesListLayout ? "Grid" : "List") {
                model.usesListLayout.toggle()
            }
            Button(model.isRefreshing ? "…" : "Refresh") {
                Task { await model.refresh() }
            }
            .disabled(model.isRefreshing)
        }
        .padding(theme.contentPadding)
    }

    private var categoryBar: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                FilterChip(
                    title: "All",
                    isSelected: model.selectedCategory == nil,
                    action: { Task { await model.selectCategory(nil) } }
                )
                ForEach(model.categories, id: \.id) { category in
                    FilterChip(
                        title: category.title,
                        isSelected: model.selectedCategory == category.title,
                        action: { Task { await model.selectCategory(category.title) } }
                    )
                }
            }
            .padding(.horizontal, theme.contentPadding)
            .padding(.bottom, 8)
        }
    }

    private var searchField: some View {
        TextField("Search library", text: $model.searchText)
            .padding(.horizontal, theme.contentPadding)
            .padding(.bottom, 8)
    }

    @ViewBuilder
    private var content: some View {
        if model.isLoading && model.entries.isEmpty {
            VStack {
                ProgressView("Loading library")
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let errorMessage = model.errorMessage, model.entries.isEmpty {
            ErrorView(message: errorMessage) {
                await model.load()
            }
        } else if model.filteredEntries.isEmpty {
            EmptyStateView(
                title: "Library is empty",
                systemSymbol: "■",
                description: "Add titles from Browse, or clear your search."
            )
        } else if model.usesListLayout {
            listContent
        } else {
            gridContent
        }
    }

    private var gridContent: some View {
        ScrollView {
            MangaGrid(items: model.filteredEntries) { entry in
                VStack(spacing: 6) {
                    MangaGridItem(entry: entry, showUnread: model.showUnreadBadges)
                    Button(entry.manga.title) {
                        path.append(Route.manga(entry.manga.id))
                    }
                }
            }
            .padding(theme.contentPadding)
        }
    }

    private var listContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(model.filteredEntries, id: \.id) { entry in
                    VStack(spacing: 0) {
                        HStack(spacing: 12) {
                            MangaCoverView(coverURL: entry.manga.coverURL, width: 48, height: 72)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(entry.manga.title)
                                    .font(theme.headlineFont)
                                    .lineLimit(1)
                                if let author = entry.manga.author {
                                    Text(author)
                                        .font(theme.captionFont)
                                        .foregroundColor(theme.secondaryLabel)
                                }
                            }
                            Spacer(minLength: 0)
                            if model.showUnreadBadges, entry.unreadCount > 0 {
                                BadgeView(text: "\(entry.unreadCount)")
                            }
                            Button("Open") {
                                path.append(Route.manga(entry.manga.id))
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
}
