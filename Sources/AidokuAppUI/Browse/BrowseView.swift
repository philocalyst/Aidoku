//
//  BrowseView.swift
//  AidokuAppUI
//

import SwiftCrossUI

public struct BrowseView: View {
    public var services: AppServices
    @Binding public var path: NavigationPath

    @State private var model: BrowseViewModel
    @Environment(\.aidokuTheme) private var theme

    public init(services: AppServices, path: Binding<NavigationPath>) {
        self.services = services
        self._path = path
        self._model = State(wrappedValue: BrowseViewModel(service: services.sources))
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            TextField("Filter sources", text: $model.searchText)
                .padding(.horizontal, theme.contentPadding)
                .padding(.bottom, 8)
            content
        }
        .task {
            await model.load()
        }
    }

    private var header: some View {
        HStack {
            Text("Browse")
                .font(.largeTitle)
                .foregroundColor(theme.accent)
            Spacer(minLength: 8)
            NavigationLink("Add Source", value: Route.addSource, path: $path)
            Button("Refresh") {
                Task { await model.load() }
            }
        }
        .padding(theme.contentPadding)
    }

    @ViewBuilder
    private var content: some View {
        if model.isLoading && model.installed.isEmpty {
            ProgressView("Loading sources")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let errorMessage = model.errorMessage, model.installed.isEmpty {
            ErrorView(message: errorMessage) { await model.load() }
        } else if model.installed.isEmpty {
            EmptyStateView(
                title: "No sources",
                systemSymbol: "◎",
                description: "Add a source list or install a self-hosted connector.",
                actionTitle: "Add Source",
                action: { path.append(Route.addSource) }
            )
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: theme.sectionSpacing) {
                    selfHostedSection
                    if !model.pinned.isEmpty {
                        section(title: "Pinned", sources: model.pinned.filter {
                            model.searchText.isEmpty
                                || $0.name.localizedCaseInsensitiveContains(model.searchText)
                        })
                    }
                    section(
                        title: "Installed",
                        sources: model.unpinned.filter {
                            model.searchText.isEmpty
                                || $0.name.localizedCaseInsensitiveContains(model.searchText)
                        }
                    )
                    updatesSection
                }
                .padding(.bottom, theme.contentPadding)
            }
        }
    }

    private var selfHostedSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionHeader("Self-hosted")
            HStack(spacing: 8) {
                NavigationLink("Komga", value: Route.komgaSetup, path: $path)
                NavigationLink("Kavita", value: Route.kavitaSetup, path: $path)
                NavigationLink("Suwayomi", value: Route.suwayomiSetup, path: $path)
                NavigationLink("Local", value: Route.localSetup, path: $path)
            }
            .padding(.horizontal, theme.contentPadding)
        }
    }

    private func section(title: String, sources: [SourceSummary]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader(title)
            ForEach(sources, id: \.id) { source in
                VStack(spacing: 0) {
                    sourceRow(source)
                    Divider()
                }
            }
        }
    }

    private var updatesSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("Available")
            ForEach(model.external, id: \.id) { source in
                VStack(spacing: 0) {
                    HStack(spacing: 12) {
                        SourceIconView(name: source.name, iconURL: source.iconURL)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(source.name)
                            Text("\(source.language.uppercased()) · v\(source.version)")
                                .font(theme.captionFont)
                                .foregroundColor(theme.secondaryLabel)
                        }
                        Spacer(minLength: 0)
                        GetButton {
                            let ok = await (try? services.sources.install(sourceKey: source.key)) ?? false
                            if ok { await model.load() }
                            return ok
                        }
                    }
                    .padding(.horizontal, theme.contentPadding)
                    .padding(.vertical, 8)
                    Divider()
                }
            }
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title.uppercased())
            .font(theme.captionFont)
            .foregroundColor(theme.secondaryLabel)
            .padding(.horizontal, theme.contentPadding)
            .padding(.top, 12)
            .padding(.bottom, 6)
    }

    private func sourceRow(_ source: SourceSummary) -> some View {
        HStack(spacing: 12) {
            SourceIconView(name: source.name, iconURL: source.iconURL)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(source.name)
                    if source.hasUpdate {
                        BadgeView(text: "UPDATE", style: .accent)
                    }
                }
                Text("\(source.language.uppercased()) · v\(source.version)")
                    .font(theme.captionFont)
                    .foregroundColor(theme.secondaryLabel)
            }
            Spacer(minLength: 0)
            Button(source.isPinned ? "Unpin" : "Pin") {
                Task { await model.pin(source) }
            }
            Button("Open") {
                path.append(Route.sourceHome(sourceKey: source.key))
            }
        }
        .padding(.horizontal, theme.contentPadding)
        .padding(.vertical, 8)
    }
}
