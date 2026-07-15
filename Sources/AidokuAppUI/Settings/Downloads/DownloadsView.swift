//
//  DownloadsView.swift
//  AidokuAppUI
//

import AidokuDomain
import SwiftCrossUI

public struct DownloadsView: View {
    public var services: AppServices
    @Binding public var path: NavigationPath

    @State private var queue: [DownloadItemDTO] = []
    @State private var isLoading = false

    @Environment(\.aidokuTheme) private var theme

    public init(services: AppServices, path: Binding<NavigationPath>) {
        self.services = services
        self._path = path
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Downloads")
                    .font(.title)
                Spacer(minLength: 8)
                NavigationLink("Downloaded", value: Route.downloadedManga(mangaKey: "all"), path: $path)
                Button("Clear Finished") {
                    Task {
                        try? await services.downloads.clearFinished()
                        await load()
                    }
                }
            }
            .padding(theme.contentPadding)

            if isLoading && queue.isEmpty {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if queue.isEmpty {
                EmptyStateView(
                    title: "No Downloads",
                    systemSymbol: "↓",
                    description: "Queued chapter downloads will appear here."
                )
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(queue, id: \.id) { item in
                            VStack(spacing: 0) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(item.mangaTitle)
                                        Text(item.chapterTitle)
                                            .font(theme.captionFont)
                                            .foregroundColor(theme.secondaryLabel)
                                        ProgressView(value: item.progress)
                                    }
                                    Spacer(minLength: 8)
                                    if item.isFinished {
                                        BadgeView(text: "DONE", style: .success)
                                    } else {
                                        Button("Cancel") {
                                            Task {
                                                try? await services.downloads.cancel(item.id)
                                                await load()
                                            }
                                        }
                                    }
                                }
                                .padding(.horizontal, theme.contentPadding)
                                .padding(.vertical, 10)
                                Divider()
                            }
                        }
                    }
                }
            }
        }
        .task { await load() }
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        queue = (try? await services.downloads.queue()) ?? []
    }
}

public struct DownloadedMangaView: View {
    public var services: AppServices
    @Binding public var path: NavigationPath

    @State private var manga: [MangaDTO] = []
    @Environment(\.aidokuTheme) private var theme

    public init(services: AppServices, path: Binding<NavigationPath>) {
        self.services = services
        self._path = path
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Downloaded Manga")
                .font(.title)
                .padding(theme.contentPadding)

            if manga.isEmpty {
                EmptyStateView(title: "Nothing Downloaded", systemSymbol: "↓")
            } else {
                ScrollView {
                    MangaGrid(items: manga) { item in
                        VStack(spacing: 6) {
                            MangaGridItem(manga: item)
                            Button(item.title) {
                                path.append(Route.manga(item.id))
                            }
                        }
                    }
                    .padding(theme.contentPadding)
                }
            }
        }
        .task {
            manga = (try? await services.downloads.downloadedManga()) ?? []
        }
    }
}
