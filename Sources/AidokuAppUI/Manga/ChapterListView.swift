//
//  ChapterListView.swift
//  AidokuAppUI
//

import AidokuDomain
import Foundation
import SwiftCrossUI

public struct ChapterListView: View {
    public var mangaID: MangaID
    public var services: AppServices
    @Binding public var path: NavigationPath

    @State private var chapters: [ChapterDTO] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var ascending = false
    @State private var query = ""

    @Environment(\.aidokuTheme) private var theme

    public init(mangaID: MangaID, services: AppServices, path: Binding<NavigationPath>) {
        self.mangaID = mangaID
        self.services = services
        self._path = path
    }

    private var displayed: [ChapterDTO] {
        var items = chapters
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !q.isEmpty {
            items = items.filter {
                ($0.title ?? "").localizedCaseInsensitiveContains(q)
                    || String(format: "%g", $0.chapterNumber ?? 0).contains(q)
            }
        }
        if ascending {
            items = items.reversed()
        }
        return items
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Chapters")
                    .font(.title2)
                Spacer(minLength: 8)
                Button(ascending ? "Oldest" : "Newest") {
                    ascending.toggle()
                }
            }
            .padding(theme.contentPadding)

            TextField("Filter chapters", text: $query)
                .padding(.horizontal, theme.contentPadding)
                .padding(.bottom, 8)

            if isLoading && chapters.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorMessage {
                ErrorView(message: errorMessage) { await load() }
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(displayed, id: \.id) { chapter in
                            VStack(spacing: 0) {
                                Button(chapter.title ?? "Chapter") {
                                    path.append(Route.reader(chapter.id))
                                }
                                .background(
                                    ChapterRow(chapter: chapter)
                                        .padding(.horizontal, theme.contentPadding)
                                )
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
        errorMessage = nil
        defer { isLoading = false }
        do {
            chapters = try await services.sources.chapters(for: mangaID)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
