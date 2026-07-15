//
//  BackupContentProvider.swift
//  AidokuBackup
//

import Foundation

/// Supplies domain data when creating a backup (implemented by the host app / persistence layer).
public protocol BackupContentProvider: Sendable {
    func libraryEntries(includeCategories: Bool) async throws -> [BackupLibraryManga]
    func history() async throws -> [BackupHistory]
    func manga() async throws -> [BackupManga]
    func chapters() async throws -> [BackupChapter]
    func trackItems() async throws -> [BackupTrackItem]
    func readingSessions() async throws -> [BackupReadingSession]
    func updates() async throws -> [BackupUpdate]
    func categories() async throws -> [BackupCategory]
    func sources() async throws -> [BackupSource]
    func sourceLists() async throws -> [String]
    /// Settings dictionary as Sendable `JsonAnyValue` entries (host converts from UserDefaults / store).
    func rawSettings() async throws -> [String: JsonAnyValue]
    /// App version string written into the backup.
    func appVersion() async -> String
}

/// Applies a backup into the host app's persistence layer.
public protocol BackupRestorer: Sendable {
    func restoreManga(_ items: [BackupManga]) async throws
    func restoreCategories(_ items: [BackupCategory]) async throws
    func restoreLibrary(_ items: [BackupLibraryManga]) async throws
    func restoreHistory(_ items: [BackupHistory]) async throws
    func restoreChapters(_ items: [BackupChapter]) async throws
    func restoreUpdates(_ items: [BackupUpdate]) async throws
    func restoreReadingSessions(_ items: [BackupReadingSession]) async throws
    func restoreTrackItems(_ items: [BackupTrackItem]) async throws
    func restoreSources(_ items: [BackupSource]) async throws
    func restoreSourceLists(_ lists: [String]) async throws
    func restoreSettings(_ settings: [String: JsonAnyValue]) async throws
}

/// Errors thrown during restore, matching legacy `BackupManager.BackupError` cases.
public enum BackupError: Error, Sendable, Equatable {
    case manga
    case categories
    case library
    case history
    case chapters
    case sessions
    case updates
    case track
    case sources
    case io(String)
    case invalidBackup

    public var stringValue: String {
        switch self {
        case .manga: return "CONTENT"
        case .categories: return "CATEGORIES"
        case .library: return "LIBRARY"
        case .history: return "HISTORY"
        case .chapters: return "CHAPTERS"
        case .sessions: return "READING_SESSIONS"
        case .updates: return "UPDATES"
        case .track: return "TRACKERS"
        case .sources: return "SOURCES"
        case .io(let message): return message
        case .invalidBackup: return "INVALID_BACKUP"
        }
    }
}

/// In-memory content provider for tests / fixtures.
public actor InMemoryBackupStore: BackupContentProvider, BackupRestorer {
    public var library: [BackupLibraryManga] = []
    public var historyItems: [BackupHistory] = []
    public var mangaItems: [BackupManga] = []
    public var chapterItems: [BackupChapter] = []
    public var tracks: [BackupTrackItem] = []
    public var sessions: [BackupReadingSession] = []
    public var updateItems: [BackupUpdate] = []
    public var categoryItems: [BackupCategory] = []
    public var sourceItems: [BackupSource] = []
    public var lists: [String] = []
    public var settings: [String: JsonAnyValue] = [:]
    public var version: String = "test"

    public init() {}

    // MARK: Provider

    public func libraryEntries(includeCategories: Bool) async throws -> [BackupLibraryManga] {
        if includeCategories {
            return library
        }
        return library.map {
            var copy = $0
            copy.categories = nil
            return copy
        }
    }

    public func history() async throws -> [BackupHistory] { historyItems }
    public func manga() async throws -> [BackupManga] { mangaItems }
    public func chapters() async throws -> [BackupChapter] { chapterItems }
    public func trackItems() async throws -> [BackupTrackItem] { tracks }
    public func readingSessions() async throws -> [BackupReadingSession] { sessions }
    public func updates() async throws -> [BackupUpdate] { updateItems }
    public func categories() async throws -> [BackupCategory] { categoryItems }
    public func sources() async throws -> [BackupSource] { sourceItems }
    public func sourceLists() async throws -> [String] { lists }
    public func rawSettings() async throws -> [String: JsonAnyValue] { settings }
    public func appVersion() async -> String { version }

    // MARK: Restorer

    public func restoreManga(_ items: [BackupManga]) async throws { mangaItems = items }
    public func restoreCategories(_ items: [BackupCategory]) async throws { categoryItems = items }
    public func restoreLibrary(_ items: [BackupLibraryManga]) async throws { library = items }
    public func restoreHistory(_ items: [BackupHistory]) async throws { historyItems = items }
    public func restoreChapters(_ items: [BackupChapter]) async throws { chapterItems = items }
    public func restoreUpdates(_ items: [BackupUpdate]) async throws { updateItems = items }
    public func restoreReadingSessions(_ items: [BackupReadingSession]) async throws { sessions = items }
    public func restoreTrackItems(_ items: [BackupTrackItem]) async throws { tracks = items }
    public func restoreSources(_ items: [BackupSource]) async throws { sourceItems = items }
    public func restoreSourceLists(_ lists: [String]) async throws { self.lists = lists }
    public func restoreSettings(_ settings: [String: JsonAnyValue]) async throws {
        var target = self.settings
        SettingsExport.applySettings(settings, to: &target)
        self.settings = target
    }
}
