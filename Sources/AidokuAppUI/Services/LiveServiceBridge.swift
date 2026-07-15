//
//  LiveServiceBridge.swift
//  AidokuAppUI
//
//  Optional adapters from AidokuServices facades → AppUI service protocols.
//  AppUI keeps its own richer UI-shaped protocols; Services stays headless.
//

import AidokuDomain
import Foundation
import os

#if canImport(AidokuServices)
import AidokuServices

// MARK: - AppServices factory

public extension AppServices {
    /// Build UI services from an `AidokuServices.AppEnvironment` composition root.
    @MainActor
    static func live(environment: AidokuServices.AppEnvironment) -> AppServices {
        let library = LiveLibraryBridge(backend: environment.library)
        let sources = LiveSourceBridge(backend: environment.sources)
        let history = LiveHistoryBridge(
            backend: environment.history,
            sources: environment.sources,
            library: environment.library
        )
        let downloads = LiveDownloadBridge(backend: environment.downloads, sources: environment.sources)
        let backups = LiveBackupBridge(backend: environment.backups)
        let tracking = LiveTrackingBridge(backend: environment.trackers)
        return AppServices(
            library: library,
            sources: sources,
            history: history,
            downloads: downloads,
            backups: backups,
            tracking: tracking,
            insights: MockInsightsService(),
            sourceLists: MockSourceListService(),
            settings: MockSettingsService()
        )
    }

    /// Convenience: preview-seeded environment bridged into AppUI services.
    @MainActor
    static func previewEnvironment() -> AppServices {
        .live(environment: .preview())
    }

    /// Convenience: live (optionally seeded) environment bridged into AppUI services.
    ///
    /// Sync path: seeded preview or GRDB partial stack (no cooperative-pool blocking).
    @MainActor
    static func liveEnvironment(seedDemoContent: Bool = true) throws -> AppServices {
        .live(environment: try .live(seedDemoContent: seedDemoContent))
    }

    /// Full production graph (NetworkClient + SourceService + downloads + trackers).
    @MainActor
    static func liveEnvironmentFull(
        options: LiveBootstrapOptions = .init()
    ) async throws -> AppServices {
        let environment = try await AidokuServices.AppEnvironment.live(options: options)
        return .live(environment: environment)
    }
}

// MARK: - Library

public final class LiveLibraryBridge: LibraryServing, LiveLibraryAddable, @unchecked Sendable {
    private let backend: any AidokuServices.LibraryServing

    public init(backend: any AidokuServices.LibraryServing) {
        self.backend = backend
    }

    public func loadLibrary(category: String?) async throws -> [LibraryEntry] {
        let all = try await backend.entries()
        guard let category, !category.isEmpty else { return all }
        return all.filter { $0.categoryTitles.contains(category) }
    }

    public func categories() async throws -> [CategoryDTO] {
        try await backend.categories().enumerated().map { offset, title in
            CategoryDTO(title: title, order: offset)
        }
    }

    public func setCategories(_ titles: [String], for manga: MangaID) async throws {
        try await backend.setCategories(id: manga, categories: titles)
    }

    public func removeFromLibrary(_ manga: MangaID) async throws {
        try await backend.remove(id: manga)
    }

    public func refreshLibrary() async throws {
        // In-memory / façade backends have nothing to pull; real engines override later.
    }

    public func addToLibrary(_ manga: MangaDTO, categories: [String] = []) async throws {
        try await backend.add(manga: manga, categories: categories)
    }
}

// MARK: - Sources

public final class LiveSourceBridge: SourceServing, @unchecked Sendable {
    private let backend: any AidokuServices.SourceServing
    private let pinnedKeys = OSAllocatedUnfairLock(initialState: Set<String>(["demo"]))

    public init(backend: any AidokuServices.SourceServing) {
        self.backend = backend
    }

    public func installedSources() async throws -> [SourceSummary] {
        let descriptors = try await backend.installedSources()
        let pins = pinnedKeys.withLock { $0 }
        return descriptors.map { descriptor in
            SourceSummary(
                key: descriptor.id.rawValue,
                name: descriptor.name,
                language: descriptor.languages.first ?? "en",
                version: descriptor.version,
                iconURL: descriptor.iconURL?.absoluteString,
                isPinned: pins.contains(descriptor.id.rawValue),
                isSelfHosted: Self.selfHostedKeys.contains(descriptor.id.rawValue),
                hasUpdate: false
            )
        }
    }

    public func externalSources(query: String?) async throws -> [ExternalSourceSummary] {
        try await backend.externalCatalog(query: query).map { descriptor in
            ExternalSourceSummary(
                key: descriptor.id.rawValue,
                name: descriptor.name,
                language: descriptor.languages.first ?? "en",
                version: descriptor.version,
                iconURL: descriptor.iconURL?.absoluteString,
                nsfw: descriptor.contentRating
            )
        }
    }

    public func install(sourceKey: String) async throws -> Bool {
        // Services install takes a URL — use a path whose last component is the key.
        let url = URL(fileURLWithPath: "/aidoku/sources/\(sourceKey)")
        _ = try await backend.install(sourceURL: url)
        return true
    }

    public func uninstall(sourceKey: String) async throws {
        try await backend.uninstall(id: SourceID(sourceKey))
    }

    public func pin(sourceKey: String, pinned: Bool) async throws {
        pinnedKeys.withLock { keys in
            if pinned {
                keys.insert(sourceKey)
            } else {
                keys.remove(sourceKey)
            }
        }
    }

    public func homeComponents(sourceKey: String) async throws -> [HomeComponentModel] {
        let sourceID = SourceID(sourceKey)
        let mangas = try await backend.homeLayout(sourceID: sourceID)
        guard !mangas.isEmpty else {
            // Fall back to full catalog when source-filtered layout is empty.
            let all = try await backend.search(query: "", sourceID: nil)
            return Self.composeHome(from: all)
        }
        return Self.composeHome(from: mangas)
    }

    public func search(query: String, sourceKey: String?) async throws -> [SearchHit] {
        let sourceID = sourceKey.map { SourceID($0) }
        let hits = try await backend.search(query: query, sourceID: sourceID)
        let sources = try await backend.installedSources()
        let nameByID = Dictionary(uniqueKeysWithValues: sources.map { ($0.id, $0.name) })
        return hits.map { manga in
            SearchHit(
                manga: manga,
                sourceName: nameByID[manga.id.sourceID] ?? manga.id.sourceKey
            )
        }
    }

    public func mangaDetails(_ id: MangaID) async throws -> MangaDTO {
        try await backend.mangaDetails(id: id)
    }

    public func chapters(for id: MangaID) async throws -> [ChapterDTO] {
        try await backend.chapters(for: id)
    }

    private static let selfHostedKeys: Set<String> = ["local", "komga", "kavita", "suwayomi"]

    private static func composeHome(from mangas: [MangaDTO]) -> [HomeComponentModel] {
        guard !mangas.isEmpty else { return [] }
        let tags = Array(Set(mangas.flatMap(\.tags))).sorted()
        return [
            .bigScroller(title: "Featured", entries: Array(mangas.prefix(4))),
            .scroller(title: "Popular", entries: mangas),
            .imageScroller(title: "Covers", entries: Array(mangas.prefix(5))),
            .list(title: "Latest Updates", entries: Array(mangas.prefix(4))),
            .chapterList(title: "Recent Chapters", entries: Array(mangas.prefix(3))),
            .filters(
                title: "Browse by Tag",
                filters: tags.isEmpty ? ["Action", "Romance", "Comedy", "Drama", "Fantasy"] : tags
            ),
            .links(title: "Links", links: [
                HomeLinkModel(title: "Website", url: "https://example.com"),
                HomeLinkModel(title: "Discord", url: "https://example.com/discord"),
            ]),
            .grid(title: "All Titles", entries: mangas),
        ]
    }
}

// MARK: - History

public final class LiveHistoryBridge: HistoryServing, HistoryProgressWriting, @unchecked Sendable {
    private let backend: any AidokuServices.HistoryServing
    private let sources: any AidokuServices.SourceServing
    private let library: any AidokuServices.LibraryServing

    public init(
        backend: any AidokuServices.HistoryServing,
        sources: any AidokuServices.SourceServing,
        library: any AidokuServices.LibraryServing
    ) {
        self.backend = backend
        self.sources = sources
        self.library = library
    }

    public func setProgress(chapterID: ChapterID, page: Int, completed: Bool) async throws {
        try await backend.setProgress(
            for: chapterID,
            progress: ReadingProgress(page: completed ? -1 : page, completed: completed)
        )
    }

    public func loadHistory(query: String?) async throws -> [HistoryEntryDTO] {
        let recent = try await backend.recentHistory(limit: 200)
        var results: [HistoryEntryDTO] = []
        results.reserveCapacity(recent.count)

        for entry in recent {
            let manga = try await resolveManga(for: entry.chapterID.mangaID)
            let chapters = (try? await sources.chapters(for: entry.chapterID.mangaID)) ?? []
            let chapterTitle = chapters.first(where: { $0.id == entry.chapterID })?.title
                ?? entry.chapterID.chapterKey
            let dto = HistoryEntryDTO(
                manga: manga,
                chapterID: entry.chapterID,
                chapterTitle: chapterTitle,
                date: entry.progress.date,
                progressPage: entry.progress.completed ? nil : max(entry.progress.page, 0),
                completed: entry.progress.completed
            )
            if let query, !query.isEmpty {
                let match = dto.manga.title.localizedCaseInsensitiveContains(query)
                    || dto.chapterTitle.localizedCaseInsensitiveContains(query)
                if !match { continue }
            }
            results.append(dto)
        }
        return results
    }

    public func delete(_ entry: HistoryEntryDTO) async throws {
        try await backend.removeHistory(chapters: [entry.chapterID])
    }

    public func clearHistory() async throws {
        let recent = try await backend.recentHistory(limit: nil)
        try await backend.removeHistory(chapters: recent.map(\.chapterID))
    }

    private func resolveManga(for id: MangaID) async throws -> MangaDTO {
        if let entry = try await library.entry(for: id) {
            return entry.manga
        }
        if let details = try? await sources.mangaDetails(id: id) {
            return details
        }
        return MangaDTO(id: id, title: id.mangaKey)
    }
}

// MARK: - Downloads

public final class LiveDownloadBridge: DownloadServing, @unchecked Sendable {
    private let backend: any AidokuServices.DownloadServing
    private let sources: any AidokuServices.SourceServing

    public init(
        backend: any AidokuServices.DownloadServing,
        sources: any AidokuServices.SourceServing
    ) {
        self.backend = backend
        self.sources = sources
    }

    public func queue() async throws -> [DownloadItemDTO] {
        let items = try await backend.downloads()
        return items.map { item in
            let progress: Double
            let finished: Bool
            switch item.state {
            case .finished:
                progress = 1
                finished = true
            case .downloading(let completed, let total):
                progress = total > 0 ? Double(completed) / Double(total) : 0
                finished = false
            case .queued, .paused:
                progress = 0
                finished = false
            case .failed, .cancelled, .none:
                progress = 0
                finished = false
            }
            return DownloadItemDTO(
                id: item.chapterID.description,
                mangaTitle: item.chapterID.mangaKey,
                chapterTitle: item.chapterID.chapterKey,
                progress: progress,
                isFinished: finished
            )
        }
    }

    public func downloadedManga() async throws -> [MangaDTO] {
        let items = try await backend.downloads()
        let finishedIDs = Set(
            items.compactMap { item -> MangaID? in
                if case .finished = item.state { return item.chapterID.mangaID }
                return nil
            }
        )
        var result: [MangaDTO] = []
        for id in finishedIDs {
            if let manga = try? await sources.mangaDetails(id: id) {
                result.append(manga)
            }
        }
        return result
    }

    public func cancel(_ id: String) async throws {
        let items = try await backend.downloads()
        let match = items.first { $0.chapterID.description == id }
        if let match {
            try await backend.cancel(chapters: [match.chapterID])
        }
    }

    public func clearFinished() async throws {
        let items = try await backend.downloads()
        for item in items {
            if case .finished = item.state {
                try await backend.removeDownload(for: item.chapterID)
            }
        }
    }
}

// MARK: - Backups

public final class LiveBackupBridge: BackupServing, @unchecked Sendable {
    private let backend: any AidokuServices.BackupServing

    public init(backend: any AidokuServices.BackupServing) {
        self.backend = backend
    }

    public func listBackups() async throws -> [BackupSummary] {
        try await backend.listBackups().map { descriptor in
            let size = (try? descriptor.url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
            return BackupSummary(
                id: descriptor.id,
                name: descriptor.name ?? descriptor.url.deletingPathExtension().lastPathComponent,
                date: descriptor.date,
                sizeBytes: size
            )
        }
    }

    public func createBackup(name: String) async throws -> BackupSummary {
        let descriptor = try await backend.createBackup(name: name, options: .all)
        let size = (try? descriptor.url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
        return BackupSummary(
            id: descriptor.id,
            name: descriptor.name ?? name,
            date: descriptor.date,
            sizeBytes: size
        )
    }

    public func restore(_ id: String) async throws {
        let backups = try await backend.listBackups()
        guard let match = backups.first(where: { $0.id == id }) else {
            throw AidokuError.notFound
        }
        try await backend.importBackup(from: match.url)
    }

    public func delete(_ id: String) async throws {
        let backups = try await backend.listBackups()
        guard let match = backups.first(where: { $0.id == id }) else { return }
        try await backend.deleteBackup(match)
    }
}

// MARK: - Tracking

public final class LiveTrackingBridge: TrackingServing, @unchecked Sendable {
    private let backend: any AidokuServices.TrackerServing
    private let catalog: [(id: String, name: String)] = [
        ("mal", "MyAnimeList"),
        ("anilist", "AniList"),
        ("shikimori", "Shikimori"),
        ("bangumi", "Bangumi"),
        ("kitsu", "Kitsu"),
        ("mangaupdates", "MangaUpdates"),
    ]

    public init(backend: any AidokuServices.TrackerServing) {
        self.backend = backend
    }

    public func trackers() async throws -> [TrackerSummary] {
        var result: [TrackerSummary] = []
        for item in catalog {
            let loggedIn = await backend.isLoggedIn(trackerID: item.id)
            result.append(TrackerSummary(id: item.id, name: item.name, isLoggedIn: loggedIn))
        }
        return result
    }

    public func login(trackerID: String) async throws {
        // In-memory tracker service exposes setLoggedIn only on the concrete type.
        if let concrete = backend as? InMemoryTrackerService {
            await concrete.setLoggedIn(trackerID: trackerID, loggedIn: true)
        }
    }

    public func logout(trackerID: String) async throws {
        if let concrete = backend as? InMemoryTrackerService {
            await concrete.setLoggedIn(trackerID: trackerID, loggedIn: false)
        }
    }
}

#endif
