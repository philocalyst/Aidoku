//
//  BackupChapter.swift
//  AidokuBackup
//

import Foundation

/// Wire-compatible chapter record.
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
}
