//
//  GlobalSearchView.swift
//  AidokuAppUI
//

import Foundation
import SwiftCrossUI

@MainActor
public final class GlobalSearchViewModel: ObservableObject {
    @Published public var query = ""
    @Published public var results: [SearchHit] = []
    @Published public var recent: [String] = ["action", "romance", "demo"]
    @Published public var isLoading = false
    @Published public var errorMessage: String?

    private let service: any SourceServing

    public init(service: any SourceServing) {
        self.service = service
    }

    public func search(commit: Bool = false) async {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else {
            results = []
            return
        }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            results = try await service.search(query: q, sourceKey: nil)
            if commit, !recent.contains(q) {
                recent.insert(q, at: 0)
                if recent.count > 10 { recent = Array(recent.prefix(10)) }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

public struct GlobalSearchView: View {
    public var services: AppServices
    @Binding public var path: NavigationPath

    @State private var model: GlobalSearchViewModel
    @Environment(\.aidokuTheme) private var theme

    public init(services: AppServices, path: Binding<NavigationPath>) {
        self.services = services
        self._path = path
        self._model = State(wrappedValue: GlobalSearchViewModel(service: services.sources))
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Search")
                .font(.largeTitle)
                .foregroundColor(theme.accent)
                .padding(theme.contentPadding)

            HStack {
                TextField("Search all sources", text: $model.query)
                Button("Go") {
                    Task { await model.search(commit: true) }
                }
            }
            .padding(.horizontal, theme.contentPadding)
            .padding(.bottom, 8)

            content
        }
        .onChange(of: model.query) {
            Task { await model.search() }
        }
    }

    @ViewBuilder
    private var content: some View {
        if model.query.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Recent")
                    .font(theme.headlineFont)
                    .padding(.horizontal, theme.contentPadding)
                if model.recent.isEmpty {
                    EmptyStateView(
                        title: "No recent searches",
                        systemSymbol: "⌕",
                        description: "Search across installed sources."
                    )
                } else {
                    ForEach(model.recent, id: \.self) { item in
                        Button(item) {
                            model.query = item
                            Task { await model.search(commit: true) }
                        }
                        .padding(.horizontal, theme.contentPadding)
                        .padding(.vertical, 6)
                    }
                    Spacer(minLength: 0)
                }
            }
        } else if model.isLoading {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let errorMessage = model.errorMessage {
            ErrorView(message: errorMessage) { await model.search(commit: true) }
        } else if model.results.isEmpty {
            EmptyStateView(
                title: "No results",
                systemSymbol: "⌕",
                description: "Nothing matched “\(model.query)”."
            )
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(model.results, id: \.id) { hit in
                        VStack(spacing: 0) {
                            HStack(spacing: 12) {
                                MangaCoverView(coverURL: hit.manga.coverURL, width: 48, height: 72)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(hit.manga.title)
                                    Text(hit.sourceName)
                                        .font(theme.captionFont)
                                        .foregroundColor(theme.secondaryLabel)
                                }
                                Spacer(minLength: 0)
                                Button("Open") {
                                    path.append(Route.manga(hit.manga.id))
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
}
