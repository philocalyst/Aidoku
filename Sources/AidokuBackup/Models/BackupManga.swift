//
//  BackupManga.swift
//  AidokuBackup
//

import Foundation

/// Wire-compatible manga record (field names match legacy backups exactly).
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
}
