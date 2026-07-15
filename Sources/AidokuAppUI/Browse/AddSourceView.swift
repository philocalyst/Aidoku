//
//  AddSourceView.swift
//  AidokuAppUI
//

import SwiftCrossUI

public struct AddSourceView: View {
    public var services: AppServices
    @Binding public var path: NavigationPath

    @State private var query = ""
    @State private var results: [ExternalSourceSummary] = []
    @State private var isLoading = false
    @State private var errorMessage: String?

    @Environment(\.aidokuTheme) private var theme

    public init(services: AppServices, path: Binding<NavigationPath>) {
        self.services = services
        self._path = path
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Add Source")
                .font(.title)
                .foregroundColor(theme.accent)

            TextField("Search external sources", text: $query)
            Button("Search") {
                Task { await search() }
            }

            if isLoading {
                ProgressView()
            } else if let errorMessage {
                ErrorView(message: errorMessage) { await search() }
            } else if results.isEmpty {
                EmptyStateView(
                    title: "Find sources",
                    systemSymbol: "◎",
                    description: "Search the configured source lists, or set up a self-hosted connector."
                )
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(results, id: \.id) { source in
                            VStack(spacing: 0) {
                                HStack {
                                    SourceIconView(name: source.name, iconURL: source.iconURL)
                                    VStack(alignment: .leading) {
                                        Text(source.name)
                                        Text(source.language.uppercased())
                                            .font(theme.captionFont)
                                            .foregroundColor(theme.secondaryLabel)
                                    }
                                    Spacer(minLength: 0)
                                    GetButton {
                                        await (try? services.sources.install(sourceKey: source.key)) ?? false
                                    }
                                }
                                .padding(.vertical, 8)
                                Divider()
                            }
                        }
                    }
                }
            }

            Divider()
            Text("Self-hosted")
                .font(theme.headlineFont)
            HStack {
                NavigationLink("Komga", value: Route.komgaSetup, path: $path)
                NavigationLink("Kavita", value: Route.kavitaSetup, path: $path)
                NavigationLink("Suwayomi", value: Route.suwayomiSetup, path: $path)
                NavigationLink("Local", value: Route.localSetup, path: $path)
            }

            Spacer(minLength: 0)
        }
        .padding(theme.contentPadding)
        .task {
            await search()
        }
    }

    private func search() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            results = try await services.sources.externalSources(
                query: query.isEmpty ? nil : query
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
