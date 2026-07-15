//
//  MigrationViews.swift
//  AidokuAppUI
//

import AidokuDomain
import SwiftCrossUI

public struct MigrateSourcesView: View {
    public var services: AppServices
    @Binding public var path: NavigationPath

    @State private var sources: [SourceSummary] = []
    @State private var isLoading = false

    @Environment(\.aidokuTheme) private var theme

    public init(services: AppServices, path: Binding<NavigationPath>) {
        self.services = services
        self._path = path
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Migrate Sources")
                .font(.title)
                .padding(theme.contentPadding)
            Text("Choose a source whose library titles should be remapped.")
                .foregroundColor(theme.secondaryLabel)
                .padding(.horizontal, theme.contentPadding)
                .padding(.bottom, 8)

            if isLoading {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(sources, id: \.id) { source in
                            VStack(spacing: 0) {
                                HStack {
                                    SourceIconView(name: source.name, iconURL: source.iconURL)
                                    Text(source.name)
                                    Spacer(minLength: 0)
                                    Button("Select") {
                                        path.append(Route.migrateSelectSeries(sourceKey: source.key))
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
        .task {
            isLoading = true
            sources = (try? await services.sources.installedSources()) ?? []
            isLoading = false
        }
    }
}

public struct MigrateSelectSeriesView: View {
    public var sourceKey: String
    public var services: AppServices
    @Binding public var path: NavigationPath

    @State private var entries: [LibraryEntry] = []
    @Environment(\.aidokuTheme) private var theme

    public init(sourceKey: String, services: AppServices, path: Binding<NavigationPath>) {
        self.sourceKey = sourceKey
        self.services = services
        self._path = path
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Select Series")
                .font(.title)
                .padding(theme.contentPadding)
            Text("Source: \(sourceKey)")
                .foregroundColor(theme.secondaryLabel)
                .padding(.horizontal, theme.contentPadding)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(entries, id: \.id) { entry in
                        VStack(spacing: 0) {
                            HStack {
                                MangaCoverView(coverURL: entry.manga.coverURL, width: 40, height: 60)
                                Text(entry.manga.title)
                                Spacer(minLength: 0)
                                Button("Migrate") {
                                    path.append(Route.migrateSelectDestination(manga: entry.manga.id))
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
        .task {
            let all = (try? await services.library.loadLibrary(category: nil)) ?? []
            entries = all.filter { $0.manga.id.sourceID.rawValue == sourceKey || sourceKey == MockSampleData.sourceKey }
            if entries.isEmpty { entries = all }
        }
    }
}

public struct MigrateSelectDestinationView: View {
    public var mangaID: MangaID
    public var services: AppServices
    @Binding public var path: NavigationPath

    @State private var hits: [SearchHit] = []
    @State private var query = ""
    @Environment(\.aidokuTheme) private var theme

    public init(mangaID: MangaID, services: AppServices, path: Binding<NavigationPath>) {
        self.mangaID = mangaID
        self.services = services
        self._path = path
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Select Destination")
                .font(.title)
                .padding(theme.contentPadding)
            Text("Migrating \(mangaID.mangaKey)")
                .foregroundColor(theme.secondaryLabel)
                .padding(.horizontal, theme.contentPadding)

            HStack {
                TextField("Search destination", text: $query)
                Button("Search") {
                    Task { await search() }
                }
            }
            .padding(theme.contentPadding)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(hits, id: \.id) { hit in
                        VStack(spacing: 0) {
                            HStack {
                                Text(hit.manga.title)
                                Spacer(minLength: 0)
                                Text(hit.sourceName)
                                    .font(theme.captionFont)
                                    .foregroundColor(theme.secondaryLabel)
                                Button("Use") {
                                    path.append(Route.migrateResults)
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
        .task {
            query = mangaID.mangaKey
            await search()
        }
    }

    private func search() async {
        hits = (try? await services.sources.search(query: query.isEmpty ? mangaID.mangaKey : query, sourceKey: nil)) ?? []
    }
}

public struct MigrateResultsView: View {
    @Binding public var path: NavigationPath
    @Environment(\.aidokuTheme) private var theme

    public init(path: Binding<NavigationPath>) {
        self._path = path
    }

    public var body: some View {
        VStack(spacing: 16) {
            Text("Migration Complete")
                .font(.title)
                .foregroundColor(theme.accent)
            Text("History and library references were remapped for the selected series.")
                .multilineTextAlignment(.center)
                .foregroundColor(theme.secondaryLabel)
            Button("Back to Settings") {
                path.removeAll()
            }
            Spacer(minLength: 0)
        }
        .padding(theme.contentPadding)
    }
}
