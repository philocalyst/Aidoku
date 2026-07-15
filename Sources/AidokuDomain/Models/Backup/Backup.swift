//
//  Backup.swift
//  AidokuDomain
//
//  Wire-compatible with Shared/Data/Backup/Models (field names preserved).
//

import Foundation

/// Full application backup document.
public struct Backup: Codable, Hashable, Sendable {
    public var library: [BackupLibraryManga]?
    public var history: [BackupHistory]?
    public var manga: [BackupManga]?
    public var chapters: [BackupChapter]?
    public var trackItems: [BackupTrackItem]?
    public var readingSessions: [BackupReadingSession]?
    public var updates: [BackupUpdate]?
    public var categories: [BackupCategory]?
    public var sources: [BackupSource]?
    public var sourceLists: [String]?
    public var settings: [String: JsonAnyValue]?
    public var date: Date
    public var name: String?
    public var automatic: Bool?
    public var version: String?

    public init(
        library: [BackupLibraryManga]? = nil,
        history: [BackupHistory]? = nil,
        manga: [BackupManga]? = nil,
        chapters: [BackupChapter]? = nil,
        trackItems: [BackupTrackItem]? = nil,
        readingSessions: [BackupReadingSession]? = nil,
        updates: [BackupUpdate]? = nil,
        categories: [BackupCategory]? = nil,
        sources: [BackupSource]? = nil,
        sourceLists: [String]? = nil,
        settings: [String: JsonAnyValue]? = nil,
        date: Date = .now,
        name: String? = nil,
        automatic: Bool? = nil,
        version: String? = nil
    ) {
        self.library = library
        self.history = history
        self.manga = manga
        self.chapters = chapters
        self.trackItems = trackItems
        self.readingSessions = readingSessions
        self.updates = updates
        self.categories = categories
        self.sources = sources
        self.sourceLists = sourceLists
        self.settings = settings
        self.date = date
        self.name = name
        self.automatic = automatic
        self.version = version
    }
}
