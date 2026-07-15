//
//  ChapterRecord.swift
//  AidokuPersistence
//

import AidokuDomain
import Foundation
import GRDB

public struct ChapterRecord: Codable, FetchableRecord, MutablePersistableRecord, Sendable, Hashable {
    public static let databaseTableName = "chapter"

    public var sourceId: String
    public var mangaId: String
    public var id: String
    public var title: String?
    public var scanlator: String?
    public var url: String?
    public var lang: String
    /// Chapter number; `nil` when unknown (Core Data used optional / -1 sentinel).
    public var chapter: Double?
    public var volume: Double?
    public var dateUploaded: Date?
    public var thumbnail: String?
    public var locked: Bool
    public var sourceOrder: Int

    public init(
        sourceId: String,
        mangaId: String,
        id: String,
        title: String? = nil,
        scanlator: String? = nil,
        url: String? = nil,
        lang: String = "en",
        chapter: Double? = nil,
        volume: Double? = nil,
        dateUploaded: Date? = nil,
        thumbnail: String? = nil,
        locked: Bool = false,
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

    public enum Columns: String, ColumnExpression {
        case sourceId, mangaId, id, title, scanlator, url, lang
        case chapter, volume, dateUploaded, thumbnail, locked, sourceOrder
    }
}

extension ChapterRecord {
    public var chapterID: ChapterID {
        ChapterID(sourceKey: sourceId, mangaKey: mangaId, chapterKey: id)
    }

    public func toDomain() -> ChapterDTO {
        ChapterDTO(
            id: chapterID,
            title: title,
            chapterNumber: chapter.map { Float($0) },
            volumeNumber: volume.map { Float($0) },
            language: lang,
            scanlator: scanlator,
            dateUploaded: dateUploaded,
            sourceOrder: sourceOrder,
            locked: locked,
            thumbnailURL: thumbnail,
            url: url
        )
    }

    public static func from(domain: ChapterDTO) -> ChapterRecord {
        ChapterRecord(
            sourceId: domain.id.sourceID.rawValue,
            mangaId: domain.id.mangaKey,
            id: domain.id.chapterKey,
            title: domain.title,
            scanlator: domain.scanlator,
            url: domain.url,
            lang: domain.language,
            chapter: domain.chapterNumber.map { Double($0) },
            volume: domain.volumeNumber.map { Double($0) },
            dateUploaded: domain.dateUploaded,
            thumbnail: domain.thumbnailURL,
            locked: domain.locked,
            sourceOrder: domain.sourceOrder
        )
    }

    public mutating func apply(domain: ChapterDTO) {
        sourceId = domain.id.sourceID.rawValue
        mangaId = domain.id.mangaKey
        id = domain.id.chapterKey
        title = domain.title
        scanlator = domain.scanlator
        url = domain.url
        lang = domain.language
        chapter = domain.chapterNumber.map { Double($0) }
        volume = domain.volumeNumber.map { Double($0) }
        dateUploaded = domain.dateUploaded
        thumbnail = domain.thumbnailURL
        locked = domain.locked
        sourceOrder = domain.sourceOrder
    }
}
