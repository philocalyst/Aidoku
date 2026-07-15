//
//  MangaRecord.swift
//  AidokuPersistence
//

import AidokuDomain
import Foundation
import GRDB

public struct MangaRecord: Codable, FetchableRecord, MutablePersistableRecord, Sendable, Hashable {
    public static let databaseTableName = "manga"

    public var sourceId: String
    public var id: String
    public var title: String
    public var author: String?
    public var artist: String?
    public var desc: String?
    /// JSON-encoded `[String]`.
    public var tags: String?
    public var cover: String?
    public var url: String?
    public var status: Int
    public var nsfw: Int
    public var viewer: Int
    public var neverUpdate: Bool
    public var nextUpdateTime: Date?
    public var chapterFlags: Int
    public var langFilter: String?
    /// JSON-encoded `[String]`.
    public var scanlatorFilter: String?
    public var editedKeys: Int32

    public init(
        sourceId: String,
        id: String,
        title: String = "",
        author: String? = nil,
        artist: String? = nil,
        desc: String? = nil,
        tags: String? = nil,
        cover: String? = nil,
        url: String? = nil,
        status: Int = 0,
        nsfw: Int = 0,
        viewer: Int = 0,
        neverUpdate: Bool = false,
        nextUpdateTime: Date? = nil,
        chapterFlags: Int = 0,
        langFilter: String? = nil,
        scanlatorFilter: String? = nil,
        editedKeys: Int32 = 0
    ) {
        self.sourceId = sourceId
        self.id = id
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

    public enum Columns: String, ColumnExpression {
        case sourceId, id, title, author, artist, desc, tags, cover, url
        case status, nsfw, viewer, neverUpdate, nextUpdateTime
        case chapterFlags, langFilter, scanlatorFilter, editedKeys
    }

    public mutating func didInsert(_ inserted: InsertionSuccess) {}
}

extension MangaRecord {
    public var mangaID: MangaID {
        MangaID(sourceKey: sourceId, mangaKey: id)
    }

    public var tagsArray: [String] {
        get { JSONCoding.decodeStringArray(tags) }
        set { tags = JSONCoding.encodeStringArray(newValue) }
    }

    public var scanlatorFilterArray: [String] {
        get { JSONCoding.decodeStringArray(scanlatorFilter) }
        set { scanlatorFilter = JSONCoding.encodeStringArray(newValue) }
    }

    public func toDTO() -> MangaRecordDTO {
        MangaRecordDTO(
            id: mangaID,
            title: title,
            author: author,
            artist: artist,
            description: desc,
            tags: tagsArray,
            coverURL: cover,
            url: url,
            status: PublishingStatus(rawValue: status) ?? .unknown,
            contentRating: ContentRating(rawValue: nsfw) ?? .safe,
            viewerRaw: viewer,
            neverUpdate: neverUpdate,
            nextUpdateTime: nextUpdateTime,
            chapterFlags: chapterFlags,
            langFilter: langFilter,
            scanlatorFilter: scanlatorFilterArray,
            editedKeys: EditedKeys(rawValue: editedKeys)
        )
    }

    public func toDomain() -> MangaDTO {
        toDTO().toDomain()
    }

    public static func from(dto: MangaRecordDTO) -> MangaRecord {
        MangaRecord(
            sourceId: dto.id.sourceID.rawValue,
            id: dto.id.mangaKey,
            title: dto.title,
            author: dto.author,
            artist: dto.artist,
            desc: dto.description,
            tags: JSONCoding.encodeStringArray(dto.tags),
            cover: dto.coverURL,
            url: dto.url,
            status: dto.status.rawValue,
            nsfw: dto.contentRating.rawValue,
            viewer: dto.viewerRaw,
            neverUpdate: dto.neverUpdate,
            nextUpdateTime: dto.nextUpdateTime,
            chapterFlags: dto.chapterFlags,
            langFilter: dto.langFilter,
            scanlatorFilter: JSONCoding.encodeStringArray(dto.scanlatorFilter),
            editedKeys: dto.editedKeys.rawValue
        )
    }

    public static func from(domain: MangaDTO, extras: MangaPersistenceExtras = .init()) -> MangaRecord {
        MangaRecord(
            sourceId: domain.id.sourceID.rawValue,
            id: domain.id.mangaKey,
            title: domain.title,
            author: domain.author,
            artist: domain.artist,
            desc: domain.description,
            tags: JSONCoding.encodeStringArray(domain.tags),
            cover: domain.coverURL,
            url: domain.url,
            status: domain.status.rawValue,
            nsfw: domain.contentRating.rawValue,
            viewer: ViewerRaw(domain: domain.viewer).rawValue,
            neverUpdate: extras.neverUpdate,
            nextUpdateTime: extras.nextUpdateTime,
            chapterFlags: extras.chapterFlags,
            langFilter: extras.langFilter,
            scanlatorFilter: JSONCoding.encodeStringArray(extras.scanlatorFilter),
            editedKeys: extras.editedKeys.rawValue
        )
    }

    /// Apply DTO fields, respecting edited keys unless `override` is true.
    public mutating func apply(dto: MangaRecordDTO, override: Bool = false) {
        let keys = EditedKeys(rawValue: editedKeys)
        sourceId = dto.id.sourceID.rawValue
        id = dto.id.mangaKey
        if override || !keys.contains(.title) { title = dto.title }
        if override || !keys.contains(.authors) { author = dto.author }
        if override || !keys.contains(.artists) { artist = dto.artist }
        if override || !keys.contains(.description) { desc = dto.description }
        if override || !keys.contains(.tags) { tagsArray = dto.tags }
        if override || !keys.contains(.cover) { cover = dto.coverURL }
        if override || !keys.contains(.url) { url = dto.url }
        if override || !keys.contains(.status) { status = dto.status.rawValue }
        if override || !keys.contains(.contentRating) { nsfw = dto.contentRating.rawValue }
        if override || !keys.contains(.viewer) { viewer = dto.viewerRaw }
        if override || !keys.contains(.neverUpdate) { neverUpdate = dto.neverUpdate }
        nextUpdateTime = dto.nextUpdateTime
        chapterFlags = dto.chapterFlags
        langFilter = dto.langFilter
        scanlatorFilterArray = dto.scanlatorFilter
        if override {
            editedKeys = dto.editedKeys.rawValue
        }
    }
}

/// Fields on manga not present on Domain `MangaDTO`.
public struct MangaPersistenceExtras: Sendable, Hashable {
    public var neverUpdate: Bool
    public var nextUpdateTime: Date?
    public var chapterFlags: Int
    public var langFilter: String?
    public var scanlatorFilter: [String]
    public var editedKeys: EditedKeys

    public init(
        neverUpdate: Bool = false,
        nextUpdateTime: Date? = nil,
        chapterFlags: Int = 0,
        langFilter: String? = nil,
        scanlatorFilter: [String] = [],
        editedKeys: EditedKeys = []
    ) {
        self.neverUpdate = neverUpdate
        self.nextUpdateTime = nextUpdateTime
        self.chapterFlags = chapterFlags
        self.langFilter = langFilter
        self.scanlatorFilter = scanlatorFilter
        self.editedKeys = editedKeys
    }
}
