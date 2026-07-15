//
//  ServiceProtocols.swift
//  AidokuAppUI
//
//  Mockable service protocols so AppUI compiles without real backends.
//

import AidokuDomain
import Foundation

// MARK: - Shared UI models

public struct SourceSummary: Hashable, Codable, Sendable, Identifiable {
    public var id: String { key }
    public var key: String
    public var name: String
    public var language: String
    public var version: Int
    public var iconURL: String?
    public var isPinned: Bool
    public var isSelfHosted: Bool
    public var hasUpdate: Bool

    public init(
        key: String,
        name: String,
        language: String = "en",
        version: Int = 1,
        iconURL: String? = nil,
        isPinned: Bool = false,
        isSelfHosted: Bool = false,
        hasUpdate: Bool = false
    ) {
        self.key = key
        self.name = name
        self.language = language
        self.version = version
        self.iconURL = iconURL
        self.isPinned = isPinned
        self.isSelfHosted = isSelfHosted
        self.hasUpdate = hasUpdate
    }
}

public struct ExternalSourceSummary: Hashable, Codable, Sendable, Identifiable {
    public var id: String { key }
    public var key: String
    public var name: String
    public var language: String
    public var version: Int
    public var iconURL: String?
    public var nsfw: ContentRating

    public init(
        key: String,
        name: String,
        language: String = "en",
        version: Int = 1,
        iconURL: String? = nil,
        nsfw: ContentRating = .safe
    ) {
        self.key = key
        self.name = name
        self.language = language
        self.version = version
        self.iconURL = iconURL
        self.nsfw = nsfw
    }
}

public struct HistoryEntryDTO: Hashable, Codable, Sendable, Identifiable {
    public var id: String { chapterID.description }
    public var manga: MangaDTO
    public var chapterID: ChapterID
    public var chapterTitle: String
    public var date: Date
    public var progressPage: Int?
    public var completed: Bool

    public init(
        manga: MangaDTO,
        chapterID: ChapterID,
        chapterTitle: String,
        date: Date = .now,
        progressPage: Int? = nil,
        completed: Bool = false
    ) {
        self.manga = manga
        self.chapterID = chapterID
        self.chapterTitle = chapterTitle
        self.date = date
        self.progressPage = progressPage
        self.completed = completed
    }
}

public struct SearchHit: Hashable, Codable, Sendable, Identifiable {
    public var id: MangaID { manga.id }
    public var manga: MangaDTO
    public var sourceName: String

    public init(manga: MangaDTO, sourceName: String) {
        self.manga = manga
        self.sourceName = sourceName
    }
}

public struct DownloadItemDTO: Hashable, Codable, Sendable, Identifiable {
    public var id: String
    public var mangaTitle: String
    public var chapterTitle: String
    public var progress: Double
    public var isFinished: Bool

    public init(
        id: String = UUID().uuidString,
        mangaTitle: String,
        chapterTitle: String,
        progress: Double = 0,
        isFinished: Bool = false
    ) {
        self.id = id
        self.mangaTitle = mangaTitle
        self.chapterTitle = chapterTitle
        self.progress = progress
        self.isFinished = isFinished
    }
}

public struct BackupSummary: Hashable, Codable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var date: Date
    public var sizeBytes: Int64

    public init(
        id: String = UUID().uuidString,
        name: String,
        date: Date = .now,
        sizeBytes: Int64 = 0
    ) {
        self.id = id
        self.name = name
        self.date = date
        self.sizeBytes = sizeBytes
    }
}

public struct CategoryDTO: Hashable, Codable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var order: Int

    public init(id: String = UUID().uuidString, title: String, order: Int = 0) {
        self.id = id
        self.title = title
        self.order = order
    }
}

public struct TrackerSummary: Hashable, Codable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var isLoggedIn: Bool

    public init(id: String, name: String, isLoggedIn: Bool = false) {
        self.id = id
        self.name = name
        self.isLoggedIn = isLoggedIn
    }
}

public struct SourceListSummary: Hashable, Codable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var url: String

    public init(id: String = UUID().uuidString, name: String, url: String) {
        self.id = id
        self.name = name
        self.url = url
    }
}

public struct ReadingInsightsDTO: Hashable, Codable, Sendable {
    public var totalChaptersRead: Int
    public var totalPagesRead: Int
    public var readingDays: Int
    public var streakDays: Int
    public var monthlyCounts: [Int]

    public init(
        totalChaptersRead: Int = 0,
        totalPagesRead: Int = 0,
        readingDays: Int = 0,
        streakDays: Int = 0,
        monthlyCounts: [Int] = Array(repeating: 0, count: 12)
    ) {
        self.totalChaptersRead = totalChaptersRead
        self.totalPagesRead = totalPagesRead
        self.readingDays = readingDays
        self.streakDays = streakDays
        self.monthlyCounts = monthlyCounts
    }
}

// MARK: - Protocols

public protocol LibraryServing: AnyObject, Sendable {
    func loadLibrary(category: String?) async throws -> [LibraryEntry]
    func categories() async throws -> [CategoryDTO]
    func setCategories(_ titles: [String], for manga: MangaID) async throws
    func removeFromLibrary(_ manga: MangaID) async throws
    func refreshLibrary() async throws
}

/// Optional library-add capability for backends that support insert.
public protocol LiveLibraryAddable: LibraryServing {
    func addToLibrary(_ manga: MangaDTO, categories: [String]) async throws
}

public extension LiveLibraryAddable {
    func addToLibrary(_ manga: MangaDTO) async throws {
        try await addToLibrary(manga, categories: [])
    }
}

public protocol SourceServing: AnyObject, Sendable {
    func installedSources() async throws -> [SourceSummary]
    func externalSources(query: String?) async throws -> [ExternalSourceSummary]
    func install(sourceKey: String) async throws -> Bool
    func uninstall(sourceKey: String) async throws
    func pin(sourceKey: String, pinned: Bool) async throws
    func homeComponents(sourceKey: String) async throws -> [HomeComponentModel]
    func search(query: String, sourceKey: String?) async throws -> [SearchHit]
    func mangaDetails(_ id: MangaID) async throws -> MangaDTO
    func chapters(for id: MangaID) async throws -> [ChapterDTO]
}

public protocol HistoryServing: AnyObject, Sendable {
    func loadHistory(query: String?) async throws -> [HistoryEntryDTO]
    func delete(_ entry: HistoryEntryDTO) async throws
    func clearHistory() async throws
}

/// Optional progress write-back used by the reader shell.
public protocol HistoryProgressWriting: AnyObject, Sendable {
    func setProgress(chapterID: ChapterID, page: Int, completed: Bool) async throws
}

public protocol DownloadServing: AnyObject, Sendable {
    func queue() async throws -> [DownloadItemDTO]
    func downloadedManga() async throws -> [MangaDTO]
    func cancel(_ id: String) async throws
    func clearFinished() async throws
}

public protocol BackupServing: AnyObject, Sendable {
    func listBackups() async throws -> [BackupSummary]
    func createBackup(name: String) async throws -> BackupSummary
    func restore(_ id: String) async throws
    func delete(_ id: String) async throws
}

public protocol TrackingServing: AnyObject, Sendable {
    func trackers() async throws -> [TrackerSummary]
    func login(trackerID: String) async throws
    func logout(trackerID: String) async throws
}

public protocol InsightsServing: AnyObject, Sendable {
    func loadInsights() async throws -> ReadingInsightsDTO
}

public protocol SourceListServing: AnyObject, Sendable {
    func lists() async throws -> [SourceListSummary]
    func addList(name: String, url: String) async throws
    func removeList(id: String) async throws
}

public protocol SettingsServing: AnyObject, Sendable {
    func bool(forKey key: String) -> Bool
    func setBool(_ value: Bool, forKey key: String)
    func string(forKey key: String) -> String?
    func setString(_ value: String?, forKey key: String)
    func stringArray(forKey key: String) -> [String]
    func setStringArray(_ value: [String], forKey key: String)
    func double(forKey key: String) -> Double
    func setDouble(_ value: Double, forKey key: String)
}
