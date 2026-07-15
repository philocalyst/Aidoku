//
//  Backup.swift
//  AidokuBackup
//

import Foundation

/// Top-level Aidoku backup document (wire-compatible with `.aib` files).
public struct Backup: Codable, Hashable, Identifiable, Sendable {
    public var id: Int { hashValue }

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
        date: Date = Date(),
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

    /// Decode from binary property list first, then JSON with seconds-since-1970 dates.
    public static func load(from url: URL) -> Backup? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return decode(data: data)
    }

    public static func decode(data: Data) -> Backup? {
        if let backup = try? PropertyListDecoder().decode(Backup.self, from: data) {
            return backup
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return try? decoder.decode(Backup.self, from: data)
    }

    /// Encode as binary property list (production `.aib` format).
    public func encodeBinaryPlist() throws -> Data {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        return try encoder.encode(self)
    }

    /// Encode as JSON with seconds-since-1970 dates (legacy / debugging).
    public func encodeJSON() throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(self)
    }
}
