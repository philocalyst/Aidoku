//
//  SourceListsView.swift
//  AidokuAppUI
//

import SwiftCrossUI

public struct SourceListsView: View {
    public var services: AppServices

    @State private var lists: [SourceListSummary] = []
    @State private var name = ""
    @State private var url = ""

    @Environment(\.aidokuTheme) private var theme

    public init(services: AppServices) {
        self.services = services
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Source Lists")
                .font(.title)
                .padding(theme.contentPadding)

            VStack(alignment: .leading, spacing: 8) {
                TextField("Name", text: $name)
                TextField("URL", text: $url)
                Button("Add List") {
                    Task {
                        guard !name.isEmpty, !url.isEmpty else { return }
                        try? await services.sourceLists.addList(name: name, url: url)
                        name = ""
                        url = ""
                        await load()
                    }
                }
            }
            .padding(.horizontal, theme.contentPadding)
            .padding(.bottom, 12)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(lists, id: \.id) { list in
                        VStack(spacing: 0) {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(list.name)
                                    Text(list.url)
                                        .font(theme.captionFont)
                                        .foregroundColor(theme.secondaryLabel)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 0)
                                Button("Remove") {
                                    Task {
                                        try? await services.sourceLists.removeList(id: list.id)
                                        await load()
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
        .task { await load() }
    }

    private func load() async {
        lists = (try? await services.sourceLists.lists()) ?? []
    }
}
