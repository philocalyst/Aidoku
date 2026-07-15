//
//  MockServices.swift
//  AidokuAppUI
//

import AidokuDomain
import Foundation

// MARK: - Sample data

enum MockSampleData {
    static let sourceKey = "mock.demo"
    static let sourceID = SourceID(sourceKey)

    static func manga(
        key: String,
        title: String,
        author: String = "Demo Author",
        unread: Int = 0
    ) -> MangaDTO {
        MangaDTO(
            id: MangaID(sourceID: sourceID, mangaKey: key),
            title: title,
            author: author,
            artist: author,
            description: """
            **\(title)** is sample series data used by the SwiftCrossUI shell.

            It demonstrates cover grids, detail headers, expandable descriptions,
            and chapter lists without requiring a live source backend.
            """,
            tags: ["Action", "Adventure", "Demo"],
            coverURL: nil,
            status: .ongoing,
            contentRating: .safe,
            viewer: .rtl
        )
    }

    static let library: [LibraryEntry] = [
        LibraryEntry(manga: manga(key: "one", title: "Crimson Blade", unread: 3), unreadCount: 3, categoryTitles: ["Reading"]),
        LibraryEntry(manga: manga(key: "two", title: "Moonlit Archive", unread: 0), unreadCount: 0, categoryTitles: ["Completed"]),
        LibraryEntry(manga: manga(key: "three", title: "Neon Harbor", unread: 12), unreadCount: 12, categoryTitles: ["Reading"]),
        LibraryEntry(manga: manga(key: "four", title: "Paper Planes", unread: 1), unreadCount: 1, categoryTitles: []),
        LibraryEntry(manga: manga(key: "five", title: "Silent Orchestra", unread: 5), unreadCount: 5, categoryTitles: ["Reading"]),
        LibraryEntry(manga: manga(key: "six", title: "Glass Garden", unread: 0), unreadCount: 0, categoryTitles: ["On Hold"]),
    ]

    static let sources: [SourceSummary] = [
        SourceSummary(key: sourceKey, name: "Demo Source", language: "en", version: 3, isPinned: true),
        SourceSummary(key: "local", name: "Local Files", language: "multi", version: 1, isSelfHosted: true),
        SourceSummary(key: "komga", name: "Komga", language: "multi", version: 2, isSelfHosted: true),
    ]

    static let external: [ExternalSourceSummary] = [
        ExternalSourceSummary(key: "ext.alpha", name: "Alpha Scans", language: "en", version: 5),
        ExternalSourceSummary(key: "ext.beta", name: "Beta Comics", language: "ja", version: 2),
        ExternalSourceSummary(key: "ext.gamma", name: "Gamma Webtoons", language: "ko", version: 8, nsfw: .suggestive),
    ]

    static func chapters(for manga: MangaID, count: Int = 24) -> [ChapterDTO] {
        (1...count).reversed().map { n in
            ChapterDTO(
                id: ChapterID(sourceID: manga.sourceID, mangaKey: manga.mangaKey, chapterKey: "ch-\(n)"),
                title: "Chapter \(n)",
                chapterNumber: Float(n),
                language: "en",
                scanlator: "Demo Group",
                dateUploaded: Date().addingTimeInterval(Double(-n) * 86_400),
                sourceOrder: count - n
            )
        }
    }

    static var history: [HistoryEntryDTO] {
        library.prefix(4).enumerated().map { index, entry in
            let chapter = chapters(for: entry.manga.id, count: 5)[0]
            return HistoryEntryDTO(
                manga: entry.manga,
                chapterID: chapter.id,
                chapterTitle: chapter.title ?? "Chapter",
                date: Date().addingTimeInterval(Double(-index) * 3_600),
                progressPage: index == 0 ? 12 : nil,
                completed: index > 1
            )
        }
    }
}

// MARK: - In-memory setting store

public final class MockSettingsService: SettingsServing, @unchecked Sendable {
    private var bools: [String: Bool] = [
        "General.incognitoMode": false,
        "General.useSystemAppearance": true,
        "Library.unreadChapterBadges": true,
        "Library.downloadedChapterBadges": true,
        "Library.opensReaderView": false,
        "Reader.downsampleImages": true,
        "History.lockHistoryTab": false,
    ]
    private var strings: [String: String] = [
        "Library.pinTitles": "updated",
        "Reader.readingMode": "auto",
        "Reader.tapZones": "left-right",
        "General.appearance": "0",
    ]
    private var stringArrays: [String: [String]] = [:]
    private var doubles: [String: Double] = [:]
    private let lock = NSLock()

    public init() {}

    public func bool(forKey key: String) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return bools[key] ?? false
    }

    public func setBool(_ value: Bool, forKey key: String) {
        lock.lock(); defer { lock.unlock() }
        bools[key] = value
    }

    public func string(forKey key: String) -> String? {
        lock.lock(); defer { lock.unlock() }
        return strings[key]
    }

    public func setString(_ value: String?, forKey key: String) {
        lock.lock(); defer { lock.unlock() }
        strings[key] = value
    }

    public func stringArray(forKey key: String) -> [String] {
        lock.lock(); defer { lock.unlock() }
        return stringArrays[key] ?? []
    }

    public func setStringArray(_ value: [String], forKey key: String) {
        lock.lock(); defer { lock.unlock() }
        stringArrays[key] = value
    }

    public func double(forKey key: String) -> Double {
        lock.lock(); defer { lock.unlock() }
        return doubles[key] ?? 0
    }

    public func setDouble(_ value: Double, forKey key: String) {
        lock.lock(); defer { lock.unlock() }
        doubles[key] = value
    }
}

// MARK: - Mock services

public final class MockLibraryService: LibraryServing, LiveLibraryAddable, @unchecked Sendable {
    private var entries = MockSampleData.library
    private var cats: [CategoryDTO] = [
        CategoryDTO(title: "Reading", order: 0),
        CategoryDTO(title: "Completed", order: 1),
        CategoryDTO(title: "On Hold", order: 2),
    ]

    public init() {}

    public func loadLibrary(category: String?) async throws -> [LibraryEntry] {
        try await Task.sleep(nanoseconds: 50_000_000)
        guard let category, !category.isEmpty else { return entries }
        return entries.filter { $0.categoryTitles.contains(category) }
    }

    public func categories() async throws -> [CategoryDTO] { cats }

    public func setCategories(_ titles: [String], for manga: MangaID) async throws {
        guard let idx = entries.firstIndex(where: { $0.manga.id == manga }) else { return }
        entries[idx].categoryTitles = titles
    }

    public func removeFromLibrary(_ manga: MangaID) async throws {
        entries.removeAll { $0.manga.id == manga }
    }

    public func refreshLibrary() async throws {
        try await Task.sleep(nanoseconds: 100_000_000)
    }

    public func addToLibrary(_ manga: MangaDTO, categories: [String] = []) async throws {
        if let idx = entries.firstIndex(where: { $0.manga.id == manga.id }) {
            entries[idx].categoryTitles = categories
        } else {
            entries.insert(LibraryEntry(manga: manga, categoryTitles: categories), at: 0)
        }
    }
}

public final class MockSourceService: SourceServing, @unchecked Sendable {
    private var installed = MockSampleData.sources

    public init() {}

    public func installedSources() async throws -> [SourceSummary] { installed }

    public func externalSources(query: String?) async throws -> [ExternalSourceSummary] {
        let all = MockSampleData.external
        guard let query, !query.isEmpty else { return all }
        return all.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    public func install(sourceKey: String) async throws -> Bool {
        try await Task.sleep(nanoseconds: 150_000_000)
        if !installed.contains(where: { $0.key == sourceKey }) {
            installed.append(SourceSummary(key: sourceKey, name: sourceKey, version: 1))
        }
        return true
    }

    public func uninstall(sourceKey: String) async throws {
        installed.removeAll { $0.key == sourceKey }
    }

    public func pin(sourceKey: String, pinned: Bool) async throws {
        guard let idx = installed.firstIndex(where: { $0.key == sourceKey }) else { return }
        installed[idx].isPinned = pinned
    }

    public func homeComponents(sourceKey: String) async throws -> [HomeComponentModel] {
        let mangas = MockSampleData.library.map(\.manga)
        return [
            .bigScroller(title: "Featured", entries: Array(mangas.prefix(4))),
            .scroller(title: "Popular", entries: mangas),
            .imageScroller(title: "Covers", entries: Array(mangas.prefix(5))),
            .list(title: "Latest Updates", entries: Array(mangas.prefix(4))),
            .chapterList(title: "Recent Chapters", entries: Array(mangas.prefix(3))),
            .filters(title: "Browse by Tag", filters: ["Action", "Romance", "Comedy", "Drama", "Fantasy"]),
            .links(title: "Links", links: [
                HomeLinkModel(title: "Website", url: "https://example.com"),
                HomeLinkModel(title: "Discord", url: "https://example.com/discord"),
            ]),
            .grid(title: "All Titles", entries: mangas),
        ]
    }

    public func search(query: String, sourceKey: String?) async throws -> [SearchHit] {
        try await Task.sleep(nanoseconds: 80_000_000)
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return [] }
        return MockSampleData.library
            .map(\.manga)
            .filter { $0.title.localizedCaseInsensitiveContains(q) }
            .map { SearchHit(manga: $0, sourceName: "Demo Source") }
    }

    public func mangaDetails(_ id: MangaID) async throws -> MangaDTO {
        if let found = MockSampleData.library.first(where: { $0.manga.id == id })?.manga {
            return found
        }
        return MockSampleData.manga(key: id.mangaKey, title: id.mangaKey)
    }

    public func chapters(for id: MangaID) async throws -> [ChapterDTO] {
        MockSampleData.chapters(for: id)
    }
}

public final class MockHistoryService: HistoryServing, HistoryProgressWriting, @unchecked Sendable {
    private var entries = MockSampleData.history

    public init() {}

    public func loadHistory(query: String?) async throws -> [HistoryEntryDTO] {
        guard let query, !query.isEmpty else { return entries }
        return entries.filter {
            $0.manga.title.localizedCaseInsensitiveContains(query)
                || $0.chapterTitle.localizedCaseInsensitiveContains(query)
        }
    }

    public func delete(_ entry: HistoryEntryDTO) async throws {
        entries.removeAll { $0.id == entry.id }
    }

    public func clearHistory() async throws {
        entries.removeAll()
    }

    public func setProgress(chapterID: ChapterID, page: Int, completed: Bool) async throws {
        if let idx = entries.firstIndex(where: { $0.chapterID == chapterID }) {
            entries[idx].progressPage = completed ? nil : page
            entries[idx].completed = completed
            entries[idx].date = .now
        } else if let manga = MockSampleData.library.first(where: { $0.manga.id == chapterID.mangaID })?.manga {
            entries.insert(
                HistoryEntryDTO(
                    manga: manga,
                    chapterID: chapterID,
                    chapterTitle: chapterID.chapterKey,
                    progressPage: completed ? nil : page,
                    completed: completed
                ),
                at: 0
            )
        }
    }
}

public final class MockDownloadService: DownloadServing, @unchecked Sendable {
    public init() {}

    public func queue() async throws -> [DownloadItemDTO] {
        [
            DownloadItemDTO(mangaTitle: "Crimson Blade", chapterTitle: "Chapter 12", progress: 0.45),
            DownloadItemDTO(mangaTitle: "Neon Harbor", chapterTitle: "Chapter 3", progress: 0.1),
            DownloadItemDTO(mangaTitle: "Paper Planes", chapterTitle: "Chapter 1", progress: 1, isFinished: true),
        ]
    }

    public func downloadedManga() async throws -> [MangaDTO] {
        Array(MockSampleData.library.prefix(2).map(\.manga))
    }

    public func cancel(_ id: String) async throws {}
    public func clearFinished() async throws {}
}

public final class MockBackupService: BackupServing, @unchecked Sendable {
    private var backups: [BackupSummary] = [
        BackupSummary(name: "Auto Backup", date: Date().addingTimeInterval(-86_400), sizeBytes: 2_400_000),
        BackupSummary(name: "Before Migration", date: Date().addingTimeInterval(-604_800), sizeBytes: 2_100_000),
    ]

    public init() {}

    public func listBackups() async throws -> [BackupSummary] { backups }

    public func createBackup(name: String) async throws -> BackupSummary {
        let item = BackupSummary(name: name, sizeBytes: 2_500_000)
        backups.insert(item, at: 0)
        return item
    }

    public func restore(_ id: String) async throws {}
    public func delete(_ id: String) async throws {
        backups.removeAll { $0.id == id }
    }
}

public final class MockTrackingService: TrackingServing, @unchecked Sendable {
    private var items: [TrackerSummary] = [
        TrackerSummary(id: "mal", name: "MyAnimeList", isLoggedIn: false),
        TrackerSummary(id: "anilist", name: "AniList", isLoggedIn: true),
        TrackerSummary(id: "shikimori", name: "Shikimori", isLoggedIn: false),
    ]

    public init() {}

    public func trackers() async throws -> [TrackerSummary] { items }

    public func login(trackerID: String) async throws {
        guard let idx = items.firstIndex(where: { $0.id == trackerID }) else { return }
        items[idx].isLoggedIn = true
    }

    public func logout(trackerID: String) async throws {
        guard let idx = items.firstIndex(where: { $0.id == trackerID }) else { return }
        items[idx].isLoggedIn = false
    }
}

public final class MockInsightsService: InsightsServing, @unchecked Sendable {
    public init() {}

    public func loadInsights() async throws -> ReadingInsightsDTO {
        ReadingInsightsDTO(
            totalChaptersRead: 428,
            totalPagesRead: 12_540,
            readingDays: 96,
            streakDays: 7,
            monthlyCounts: [12, 18, 9, 22, 30, 14, 28, 35, 20, 16, 24, 40]
        )
    }
}

public final class MockSourceListService: SourceListServing, @unchecked Sendable {
    private var items: [SourceListSummary] = [
        SourceListSummary(name: "Official", url: "https://raw.githubusercontent.com/Aidoku/aidoku-community-sources/main/index.min.json"),
    ]

    public init() {}

    public func lists() async throws -> [SourceListSummary] { items }

    public func addList(name: String, url: String) async throws {
        items.append(SourceListSummary(name: name, url: url))
    }

    public func removeList(id: String) async throws {
        items.removeAll { $0.id == id }
    }
}
