//
//  MangaDetailView.swift
//  AidokuAppUI
//

import AidokuDomain
import SwiftCrossUI

@MainActor
public final class MangaDetailViewModel: ObservableObject {
    @Published public var manga: MangaDTO?
    @Published public var chapters: [ChapterDTO] = []
    @Published public var isLoading = false
    @Published public var errorMessage: String?
    @Published public var inLibrary = false
    @Published public var readChapterKeys: Set<String> = []
    @Published public var isTogglingLibrary = false

    public let mangaID: MangaID
    private let sources: any SourceServing
    private let library: any LibraryServing

    public init(mangaID: MangaID, sources: any SourceServing, library: any LibraryServing) {
        self.mangaID = mangaID
        self.sources = sources
        self.library = library
    }

    public func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            manga = try await sources.mangaDetails(mangaID)
            chapters = try await sources.chapters(for: mangaID)
            let entries = try await library.loadLibrary(category: nil)
            inLibrary = entries.contains { $0.manga.id == mangaID }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func toggleLibrary() async {
        guard let manga else { return }
        isTogglingLibrary = true
        defer { isTogglingLibrary = false }
        do {
            if inLibrary {
                try await library.removeFromLibrary(manga.id)
                inLibrary = false
            } else if let addable = library as? LiveLibraryAddable {
                try await addable.addToLibrary(manga)
                inLibrary = true
            } else {
                inLibrary = true
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public var nextUnread: ChapterDTO? {
        chapters.last { !readChapterKeys.contains($0.id.chapterKey) } ?? chapters.last
    }
}

public struct MangaDetailView: View {
    public var mangaID: MangaID
    public var services: AppServices
    @Binding public var path: NavigationPath

    @State private var model: MangaDetailViewModel
    @Environment(\.aidokuTheme) private var theme

    public init(mangaID: MangaID, services: AppServices, path: Binding<NavigationPath>) {
        self.mangaID = mangaID
        self.services = services
        self._path = path
        self._model = State(wrappedValue: MangaDetailViewModel(
            mangaID: mangaID,
            sources: services.sources,
            library: services.library
        ))
    }

    public var body: some View {
        Group {
            if model.isLoading && model.manga == nil {
                ProgressView("Loading…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorMessage = model.errorMessage, model.manga == nil {
                ErrorView(message: errorMessage) { await model.load() }
            } else if let manga = model.manga {
                ScrollView {
                    VStack(alignment: .leading, spacing: theme.sectionSpacing) {
                        header(manga)
                        if let description = manga.description, !description.isEmpty {
                            ExpandableMarkdownDescription(markdown: description)
                                .padding(.horizontal, theme.contentPadding)
                        }
                        tagsRow(manga.tags)
                        chapterHeader
                        ForEach(Array(model.chapters.prefix(30)), id: \.id) { chapter in
                            VStack(spacing: 0) {
                                Button(chapter.title ?? "Chapter") {
                                    path.append(Route.reader(chapter.id))
                                }
                                .background(
                                    ChapterRow(
                                        chapter: chapter,
                                        read: model.readChapterKeys.contains(chapter.id.chapterKey)
                                    )
                                    .padding(.horizontal, theme.contentPadding)
                                )
                                Divider()
                            }
                        }
                        if model.chapters.count > 30 {
                            NavigationLink(
                                "View all \(model.chapters.count) chapters",
                                value: Route.chapterList(mangaID),
                                path: $path
                            )
                            .padding(theme.contentPadding)
                        }
                    }
                    .padding(.bottom, theme.contentPadding)
                }
            }
        }
        .task { await model.load() }
    }

    private func header(_ manga: MangaDTO) -> some View {
        HStack(alignment: .top, spacing: 14) {
            MangaCoverView(coverURL: manga.coverURL, width: 120, height: 180)
            VStack(alignment: .leading, spacing: 8) {
                Text(manga.title)
                    .font(.title2)
                if let author = manga.author {
                    Text(author)
                        .foregroundColor(theme.secondaryLabel)
                }
                Text(statusLabel(manga.status))
                    .font(theme.captionFont)
                    .foregroundColor(theme.secondaryLabel)

                HStack {
                    Button(model.inLibrary ? "In Library" : "Add to Library") {
                        Task { await model.toggleLibrary() }
                    }
                    .disabled(model.isTogglingLibrary)
                    if let next = model.nextUnread {
                        Button("Read") {
                            path.append(Route.reader(next.id))
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(theme.contentPadding)
    }

    private var chapterHeader: some View {
        HStack {
            Text("Chapters")
                .font(theme.headlineFont)
            Spacer(minLength: 0)
            Text("\(model.chapters.count)")
                .foregroundColor(theme.secondaryLabel)
            NavigationLink("All", value: Route.chapterList(mangaID), path: $path)
        }
        .padding(.horizontal, theme.contentPadding)
    }

    private func tagsRow(_ tags: [String]) -> some View {
        FilterChipBar(titles: tags, selected: [], onToggle: { _ in })
    }

    private func statusLabel(_ status: PublishingStatus) -> String {
        switch status {
        case .unknown: "Unknown"
        case .ongoing: "Ongoing"
        case .completed: "Completed"
        case .cancelled: "Cancelled"
        case .hiatus: "Hiatus"
        case .notPublished: "Not Published"
        }
    }
}
