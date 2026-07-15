//
//  HistoryView.swift
//  AidokuAppUI
//

import SwiftCrossUI

public struct HistoryView: View {
    public var services: AppServices
    @Binding public var path: NavigationPath

    @State private var model: HistoryViewModel
    @Environment(\.aidokuTheme) private var theme

    public init(services: AppServices, path: Binding<NavigationPath>) {
        self.services = services
        self._path = path
        self._model = State(wrappedValue: HistoryViewModel(
            service: services.history,
            settings: services.settings
        ))
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("History")
                    .font(.largeTitle)
                    .foregroundColor(theme.accent)
                Spacer(minLength: 8)
                Button("Clear") {
                    Task { await model.clear() }
                }
            }
            .padding(theme.contentPadding)

            if model.locked {
                EmptyStateView(
                    title: "History Locked",
                    systemSymbol: "🔒",
                    description: "Unlock to view reading history.",
                    actionTitle: "Unlock",
                    action: { model.unlock() }
                )
            } else {
                TextField("Search history", text: $model.searchText)
                    .padding(.horizontal, theme.contentPadding)
                    .padding(.bottom, 8)
                    .onChange(of: model.searchText) {
                        Task { await model.load() }
                    }

                if model.isLoading && model.sections.isEmpty {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let errorMessage = model.errorMessage, model.sections.isEmpty {
                    ErrorView(message: errorMessage) { await model.load() }
                } else if model.sections.isEmpty {
                    EmptyStateView(
                        title: "No History",
                        systemSymbol: "◷",
                        description: "Chapters you read will show up here."
                    )
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(model.sections, id: \.id) { section in
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(section.title.uppercased())
                                        .font(theme.captionFont)
                                        .foregroundColor(theme.secondaryLabel)
                                        .padding(.horizontal, theme.contentPadding)

                                    ForEach(section.entries, id: \.id) { entry in
                                        VStack(spacing: 0) {
                                            HStack(spacing: 12) {
                                                MangaCoverView(
                                                    coverURL: entry.manga.coverURL,
                                                    width: 48,
                                                    height: 72
                                                )
                                                VStack(alignment: .leading, spacing: 4) {
                                                    Text(entry.manga.title)
                                                        .lineLimit(1)
                                                    Text(entry.chapterTitle)
                                                        .font(theme.captionFont)
                                                        .foregroundColor(theme.secondaryLabel)
                                                }
                                                Spacer(minLength: 0)
                                                Button("Open") {
                                                    path.append(Route.reader(entry.chapterID))
                                                }
                                                Button("Delete") {
                                                    Task { await model.delete(entry) }
                                                }
                                            }
                                            .padding(.horizontal, theme.contentPadding)
                                            .padding(.vertical, 6)
                                            Divider()
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.bottom, theme.contentPadding)
                    }
                }
            }
        }
        .task { await model.load() }
    }
}
