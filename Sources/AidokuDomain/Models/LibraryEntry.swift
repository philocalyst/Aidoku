//
//  LibraryEntry.swift
//  AidokuDomain
//

import Foundation

/// A series in the user's library with reading timestamps.
public struct LibraryEntry: Hashable, Codable, Sendable, Identifiable {
    public var id: MangaID { manga.id }
    public var manga: MangaDTO
    public var dateAdded: Date
    public var lastOpened: Date
    public var lastRead: Date?
    public var lastUpdated: Date
    public var lastUpdatedChapters: Date?
    public var lastChapter: Date?
    public var unreadCount: Int
    public var chapterCount: Int
    public var downloadCount: Int
    public var categoryTitles: [String]

    public init(
        manga: MangaDTO,
        dateAdded: Date = .now,
        lastOpened: Date = .now,
        lastRead: Date? = nil,
        lastUpdated: Date = .now,
        lastUpdatedChapters: Date? = nil,
        lastChapter: Date? = nil,
        unreadCount: Int = 0,
        chapterCount: Int = 0,
        downloadCount: Int = 0,
        categoryTitles: [String] = []
    ) {
        self.manga = manga
        self.dateAdded = dateAdded
        self.lastOpened = lastOpened
        self.lastRead = lastRead
        self.lastUpdated = lastUpdated
        self.lastUpdatedChapters = lastUpdatedChapters
        self.lastChapter = lastChapter
        self.unreadCount = unreadCount
        self.chapterCount = chapterCount
        self.downloadCount = downloadCount
        self.categoryTitles = categoryTitles
    }

    public var title: String { manga.title }
    public var hasUnread: Bool { unreadCount > 0 }
}
