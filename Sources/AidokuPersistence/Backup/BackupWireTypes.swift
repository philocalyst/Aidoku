//
//  BackupWireTypes.swift
//  AidokuPersistence
//
//  Codable wire format compatible with Shared/Data/Backup Models
//  (binary plist primary, JSON with secondsSince1970 fallback).
//

import Foundation

// MARK: - Root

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

    /// Load from file: binary plist first, then JSON (secondsSince1970 dates).
    public static func load(from url: URL) -> Backup? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return decode(from: data)
    }

    public static func decode(from data: Data) -> Backup? {
        if let backup = try? PropertyListDecoder().decode(Backup.self, from: data) {
            return backup
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return try? decoder.decode(Backup.self, from: data)
    }

    /// Encode as binary property list (default Aidoku `.aib` format).
    public func encodeBinaryPlist() throws -> Data {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        return try encoder.encode(self)
    }

    /// Encode as JSON with secondsSince1970 dates (fallback format).
    public func encodeJSON() throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(self)
    }
}

// MARK: - Manga

public struct BackupManga: Codable, Hashable, Sendable {
    public var id: String
    public var sourceId: String
    public var title: String
    public var author: String?
    public var artist: String?
    public var desc: String?
    public var tags: [String]?
    public var cover: String?
    public var url: String?
    public var status: Int
    public var nsfw: Int
    public var viewer: Int
    public var neverUpdate: Bool?
    public var nextUpdateTime: Date?
    public var chapterFlags: Int?
    public var langFilter: String?
    public var scanlatorFilter: [String]?
    public var editedKeys: Int?

    public init(
        id: String,
        sourceId: String,
        title: String,
        author: String? = nil,
        artist: String? = nil,
        desc: String? = nil,
        tags: [String]? = nil,
        cover: String? = nil,
        url: String? = nil,
        status: Int = 0,
        nsfw: Int = 0,
        viewer: Int = 0,
        neverUpdate: Bool? = nil,
        nextUpdateTime: Date? = nil,
        chapterFlags: Int? = nil,
        langFilter: String? = nil,
        scanlatorFilter: [String]? = nil,
        editedKeys: Int? = nil
    ) {
        self.id = id
        self.sourceId = sourceId
        self.title = title
        self.author = author
        self.artist = artist
        self.desc = desc
        self.tags = tags
        self.cover = cover
        self.url = url
        self.status = status
        self.nsfw = nsfw
        self.viewer = viewer
        self.neverUpdate = neverUpdate
        self.nextUpdateTime = nextUpdateTime
        self.chapterFlags = chapterFlags
        self.langFilter = langFilter
        self.scanlatorFilter = scanlatorFilter
        self.editedKeys = editedKeys
    }

    public init(record: MangaRecord) {
        id = record.id
        sourceId = record.sourceId
        title = record.title
        author = record.author
        artist = record.artist
        desc = record.desc
        tags = record.tagsArray
        cover = record.cover
        url = record.url
        status = record.status
        nsfw = record.nsfw
        viewer = record.viewer
        neverUpdate = record.neverUpdate
        nextUpdateTime = record.nextUpdateTime
        chapterFlags = record.chapterFlags
        langFilter = record.langFilter
        scanlatorFilter = record.scanlatorFilterArray
        editedKeys = Int(record.editedKeys)
    }

    public func toRecord() -> MangaRecord {
        MangaRecord(
            sourceId: sourceId,
            id: id,
            title: title,
            author: author,
            artist: artist,
            desc: desc,
            tags: JSONCoding.encodeStringArray(tags),
            cover: cover,
            url: url,
            status: status,
            nsfw: nsfw,
            viewer: viewer,
            neverUpdate: neverUpdate ?? false,
            nextUpdateTime: nextUpdateTime,
            chapterFlags: chapterFlags ?? 0,
            langFilter: langFilter,
            scanlatorFilter: JSONCoding.encodeStringArray(scanlatorFilter),
            editedKeys: Int32(editedKeys ?? 0)
        )
    }
}

// MARK: - Chapter

public struct BackupChapter: Codable, Hashable, Sendable {
    public var sourceId: String
    public var mangaId: String
    public var id: String
    public var title: String?
    public var scanlator: String?
    public var url: String?
    public var lang: String
    public var chapter: Float?
    public var volume: Float?
    public var dateUploaded: Date?
    public var thumbnail: String?
    public var locked: Bool?
    public var sourceOrder: Int

    public init(
        sourceId: String,
        mangaId: String,
        id: String,
        title: String? = nil,
        scanlator: String? = nil,
        url: String? = nil,
        lang: String = "en",
        chapter: Float? = nil,
        volume: Float? = nil,
        dateUploaded: Date? = nil,
        thumbnail: String? = nil,
        locked: Bool? = nil,
        sourceOrder: Int = 0
    ) {
        self.sourceId = sourceId
        self.mangaId = mangaId
        self.id = id
        self.title = title
        self.scanlator = scanlator
        self.url = url
        self.lang = lang
        self.chapter = chapter
        self.volume = volume
        self.dateUploaded = dateUploaded
        self.thumbnail = thumbnail
        self.locked = locked
        self.sourceOrder = sourceOrder
    }

    public init(record: ChapterRecord) {
        sourceId = record.sourceId
        mangaId = record.mangaId
        id = record.id
        title = record.title
        scanlator = record.scanlator
        url = record.url
        lang = record.lang
        chapter = record.chapter.map { Float($0) }
        volume = record.volume.map { Float($0) }
        dateUploaded = record.dateUploaded
        thumbnail = record.thumbnail
        locked = record.locked
        sourceOrder = record.sourceOrder
    }

    public func toRecord() -> ChapterRecord {
        ChapterRecord(
            sourceId: sourceId,
            mangaId: mangaId,
            id: id,
            title: title,
            scanlator: scanlator,
            url: url,
            lang: lang,
            chapter: chapter.map { Double($0) },
            volume: volume.map { Double($0) },
            dateUploaded: dateUploaded,
            thumbnail: thumbnail,
            locked: locked ?? false,
            sourceOrder: sourceOrder
        )
    }
}

// MARK: - History

public struct BackupHistory: Codable, Hashable, Sendable {
    public var dateRead: Date
    public var sourceId: String
    public var chapterId: String
    public var mangaId: String
    public var progress: Int?
    public var total: Int?
    public var completed: Bool

    public init(
        dateRead: Date,
        sourceId: String,
        chapterId: String,
        mangaId: String,
        progress: Int? = nil,
        total: Int? = nil,
        completed: Bool = false
    ) {
        self.dateRead = dateRead
        self.sourceId = sourceId
        self.chapterId = chapterId
        self.mangaId = mangaId
        self.progress = progress
        self.total = total
        self.completed = completed
    }

    public init(record: HistoryRecord) {
        dateRead = record.dateRead
        sourceId = record.sourceId
        chapterId = record.chapterId
        mangaId = record.mangaId
        progress = record.progress
        total = record.total
        completed = record.completed
    }

    public func toRecord() -> HistoryRecord {
        HistoryRecord(
            sourceId: sourceId,
            mangaId: mangaId,
            chapterId: chapterId,
            dateRead: dateRead,
            progress: progress ?? -1,
            total: total ?? 0,
            completed: completed
        )
    }
}

// MARK: - Library

public struct BackupLibraryManga: Codable, Hashable, Sendable {
    public var lastOpened: Date
    public var lastUpdated: Date
    public var lastUpdatedChapters: Date?
    public var lastChapter: Date?
    public var lastRead: Date?
    public var dateAdded: Date
    public var categories: [String]?
    public var mangaId: String
    public var sourceId: String

    public init(
        lastOpened: Date,
        lastUpdated: Date,
        lastUpdatedChapters: Date? = nil,
        lastChapter: Date? = nil,
        lastRead: Date? = nil,
        dateAdded: Date,
        categories: [String]? = nil,
        mangaId: String,
        sourceId: String
    ) {
        self.lastOpened = lastOpened
        self.lastUpdated = lastUpdated
        self.lastUpdatedChapters = lastUpdatedChapters
        self.lastChapter = lastChapter
        self.lastRead = lastRead
        self.dateAdded = dateAdded
        self.categories = categories
        self.mangaId = mangaId
        self.sourceId = sourceId
    }

    public init(record: LibraryMangaRecord, categories: [String]? = nil) {
        lastOpened = record.lastOpened
        lastUpdated = record.lastUpdated
        lastUpdatedChapters = record.lastUpdatedChapters
        lastChapter = record.lastChapter
        lastRead = record.lastRead
        dateAdded = record.dateAdded
        mangaId = record.mangaId
        sourceId = record.sourceId
        self.categories = categories
    }

    public func toRecord() -> LibraryMangaRecord {
        LibraryMangaRecord(
            sourceId: sourceId,
            mangaId: mangaId,
            dateAdded: dateAdded,
            lastOpened: lastOpened,
            lastUpdated: lastUpdated,
            lastUpdatedChapters: lastUpdatedChapters ?? lastUpdated,
            lastChapter: lastChapter,
            lastRead: lastRead
        )
    }
}

// MARK: - Category

public struct BackupCategory: Hashable, Sendable {
    public var title: String?
    public var sort: Int?
    public var group: Bool?
    public var data: Data?

    public init(title: String?, sort: Int? = nil, group: Bool? = nil, data: Data? = nil) {
        self.title = title
        self.sort = sort
        self.group = group
        self.data = data
    }

    public init(record: CategoryRecord) {
        title = record.title
        sort = record.sort
        group = record.isGroup
        data = record.data
    }

    public func toRecord() -> CategoryRecord {
        CategoryRecord(
            title: title ?? "",
            sort: sort ?? 0,
            isGroup: group ?? false,
            data: data
        )
    }
}

extension BackupCategory: Codable {
    public init(from decoder: Decoder) throws {
        // Legacy: bare string title
        let container = try decoder.singleValueContainer()
        if let title = try? container.decode(String.self) {
            self.title = title
            self.sort = nil
            self.group = nil
            self.data = nil
            return
        }
        let objectContainer = try decoder.container(keyedBy: CodingKeys.self)
        self.title = try? objectContainer.decodeIfPresent(String.self, forKey: .title)
        self.sort = try? objectContainer.decodeIfPresent(Int.self, forKey: .sort)
        self.group = try? objectContainer.decodeIfPresent(Bool.self, forKey: .group)
        self.data = try? objectContainer.decodeIfPresent(Data.self, forKey: .data)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(title, forKey: .title)
        try container.encodeIfPresent(sort, forKey: .sort)
        try container.encodeIfPresent(group, forKey: .group)
        try container.encodeIfPresent(data, forKey: .data)
    }

    private enum CodingKeys: String, CodingKey {
        case title, sort, group, data
    }
}

// MARK: - Track

public struct BackupTrackItem: Codable, Hashable, Sendable {
    public var id: String
    public var trackerId: String
    public var mangaId: String
    public var sourceId: String
    public var title: String?
    public var chapterOffset: Int?

    public init(
        id: String,
        trackerId: String,
        mangaId: String,
        sourceId: String,
        title: String? = nil,
        chapterOffset: Int? = nil
    ) {
        self.id = id
        self.trackerId = trackerId
        self.mangaId = mangaId
        self.sourceId = sourceId
        self.title = title
        self.chapterOffset = chapterOffset
    }

    public init(record: TrackRecord) {
        id = record.id
        trackerId = record.trackerId
        mangaId = record.mangaId
        sourceId = record.sourceId
        title = record.title
        chapterOffset = record.chapterOffset
    }

    public func toRecord() -> TrackRecord {
        TrackRecord(
            id: id,
            trackerId: trackerId,
            sourceId: sourceId,
            mangaId: mangaId,
            title: title,
            chapterOffset: chapterOffset ?? 0
        )
    }
}

// MARK: - Source

public struct BackupSource: Hashable, Sendable {
    public var id: String
    public var apiVersion: String?
    public var config: Data?

    public init(id: String, apiVersion: String? = nil, config: Data? = nil) {
        self.id = id
        self.apiVersion = apiVersion
        self.config = config
    }

    public init(record: SourceRecord) {
        id = record.id
        apiVersion = record.apiVersion
        config = record.customSource
    }

    public func toRecord() -> SourceRecord? {
        guard let config, let apiVersion else { return nil }
        return SourceRecord(id: id, apiVersion: apiVersion, customSource: config)
    }
}

extension BackupSource: Codable {
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let id = try? container.decode(String.self) {
            self.id = id
            self.apiVersion = nil
            self.config = nil
            return
        }
        let objectContainer = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try objectContainer.decode(String.self, forKey: .id)
        self.apiVersion = try? objectContainer.decodeIfPresent(String.self, forKey: .apiVersion)
        self.config = try? objectContainer.decodeIfPresent(Data.self, forKey: .config)
    }

    public func encode(to encoder: Encoder) throws {
        if let config {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(id, forKey: .id)
            try container.encode(apiVersion, forKey: .apiVersion)
            try container.encode(config, forKey: .config)
        } else {
            var container = encoder.singleValueContainer()
            try container.encode(id)
        }
    }

    private enum CodingKeys: String, CodingKey {
        case id, apiVersion, config
    }
}

// MARK: - Update

public struct BackupUpdate: Codable, Hashable, Sendable {
    public var date: Date
    public var viewed: Bool
    public var sourceId: String
    public var mangaId: String
    public var chapterId: String

    public init(date: Date, viewed: Bool, sourceId: String, mangaId: String, chapterId: String) {
        self.date = date
        self.viewed = viewed
        self.sourceId = sourceId
        self.mangaId = mangaId
        self.chapterId = chapterId
    }

    public init(record: MangaUpdateRecord) {
        date = record.date
        viewed = record.viewed
        sourceId = record.sourceId
        mangaId = record.mangaId
        chapterId = record.chapterId
    }

    public func toRecord() -> MangaUpdateRecord {
        MangaUpdateRecord(
            sourceId: sourceId,
            mangaId: mangaId,
            chapterId: chapterId,
            date: date,
            viewed: viewed
        )
    }
}

// MARK: - Reading session

public struct BackupReadingSession: Codable, Hashable, Sendable {
    public var pagesRead: Int
    public var startDate: Date
    public var endDate: Date
    public var sourceId: String
    public var mangaId: String
    public var chapterId: String

    public init(
        pagesRead: Int,
        startDate: Date,
        endDate: Date,
        sourceId: String,
        mangaId: String,
        chapterId: String
    ) {
        self.pagesRead = pagesRead
        self.startDate = startDate
        self.endDate = endDate
        self.sourceId = sourceId
        self.mangaId = mangaId
        self.chapterId = chapterId
    }

    public init?(record: ReadingSessionRecord) {
        pagesRead = record.pagesRead
        startDate = record.startDate
        endDate = record.endDate
        sourceId = record.sourceId
        mangaId = record.mangaId
        chapterId = record.chapterId
    }

    public func toRecord() -> ReadingSessionRecord {
        ReadingSessionRecord(
            sourceId: sourceId,
            mangaId: mangaId,
            chapterId: chapterId,
            startDate: startDate,
            endDate: endDate,
            pagesRead: pagesRead
        )
    }
}
