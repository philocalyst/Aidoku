//
//  BackupLibraryManga.swift
//  AidokuBackup
//

import Foundation

/// Wire-compatible library entry record.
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
}
