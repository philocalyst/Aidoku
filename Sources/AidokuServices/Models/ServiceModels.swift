//
//  ServiceModels.swift
//  AidokuServices
//
//  Lightweight DTOs used by service facades (not persistence schema).
//

import AidokuDomain
import Foundation

// MARK: - History

public struct ReadingProgress: Sendable, Hashable, Codable {
    /// Page index (0-based). Use `-1` for completed (matches legacy history encoding).
    public var page: Int
    public var totalPages: Int?
    public var scrollPosition: Double?
    public var date: Date
    public var completed: Bool

    public init(
        page: Int = 0,
        totalPages: Int? = nil,
        scrollPosition: Double? = nil,
        date: Date = .now,
        completed: Bool = false
    ) {
        self.page = page
        self.totalPages = totalPages
        self.scrollPosition = scrollPosition
        self.date = date
        self.completed = completed
    }
}

public struct ChapterHistoryEntry: Sendable, Hashable, Codable, Identifiable {
    public var id: ChapterID { chapterID }
    public var chapterID: ChapterID
    public var progress: ReadingProgress

    public init(chapterID: ChapterID, progress: ReadingProgress) {
        self.chapterID = chapterID
        self.progress = progress
    }
}

// MARK: - Sources

public struct SourceDescriptor: Sendable, Hashable, Codable, Identifiable {
    public var id: SourceID
    public var name: String
    public var version: Int
    public var languages: [String]
    public var iconURL: URL?
    public var contentRating: ContentRating

    public init(
        id: SourceID,
        name: String,
        version: Int = 1,
        languages: [String] = ["en"],
        iconURL: URL? = nil,
        contentRating: ContentRating = .safe
    ) {
        self.id = id
        self.name = name
        self.version = version
        self.languages = languages
        self.iconURL = iconURL
        self.contentRating = contentRating
    }
}

// MARK: - Downloads

public enum DownloadState: Sendable, Hashable, Codable {
    case none
    case queued
    case downloading(completed: Int, total: Int)
    case paused
    case finished
    case failed(message: String)
    case cancelled
}

public struct DownloadDescriptor: Sendable, Hashable, Codable, Identifiable {
    public var id: ChapterID { chapterID }
    public var chapterID: ChapterID
    public var state: DownloadState

    public init(chapterID: ChapterID, state: DownloadState = .queued) {
        self.chapterID = chapterID
        self.state = state
    }
}

// MARK: - Backups

public struct BackupDescriptor: Sendable, Hashable, Codable, Identifiable {
    public var id: String { url.absoluteString }
    public var name: String?
    public var date: Date
    public var url: URL

    public init(name: String? = nil, date: Date = .now, url: URL) {
        self.name = name
        self.date = date
        self.url = url
    }
}

public struct BackupOptions: Sendable, Hashable {
    public var library: Bool
    public var history: Bool
    public var categories: Bool
    public var settings: Bool
    public var sources: Bool
    public var tracking: Bool

    public init(
        library: Bool = true,
        history: Bool = true,
        categories: Bool = true,
        settings: Bool = true,
        sources: Bool = true,
        tracking: Bool = true
    ) {
        self.library = library
        self.history = history
        self.categories = categories
        self.settings = settings
        self.sources = sources
        self.tracking = tracking
    }

    public static let all = BackupOptions()
}

// MARK: - Trackers

public struct TrackerLink: Sendable, Hashable, Codable, Identifiable {
    public var id: String { "\(trackerID):\(remoteID)" }
    public var trackerID: String
    public var remoteID: String
    public var title: String?
    public var chapterOffset: Int

    public init(
        trackerID: String,
        remoteID: String,
        title: String? = nil,
        chapterOffset: Int = 0
    ) {
        self.trackerID = trackerID
        self.remoteID = remoteID
        self.title = title
        self.chapterOffset = chapterOffset
    }
}

// MARK: - Images

public struct LoadedImage: Sendable, Hashable {
    public var data: Data
    public var mimeType: String?
    public var sourceURL: URL?

    public init(data: Data, mimeType: String? = nil, sourceURL: URL? = nil) {
        self.data = data
        self.mimeType = mimeType
        self.sourceURL = sourceURL
    }
}
