//
//  TrackRecord.swift
//  AidokuPersistence
//

import AidokuDomain
import Foundation
import GRDB

public struct TrackRecord: Codable, FetchableRecord, MutablePersistableRecord, Sendable, Hashable {
    public static let databaseTableName = "track"

    /// Remote id on the tracker service.
    public var id: String
    public var trackerId: String
    public var sourceId: String
    public var mangaId: String
    public var title: String?
    public var chapterOffset: Int

    public init(
        id: String,
        trackerId: String,
        sourceId: String,
        mangaId: String,
        title: String? = nil,
        chapterOffset: Int = 0
    ) {
        self.id = id
        self.trackerId = trackerId
        self.sourceId = sourceId
        self.mangaId = mangaId
        self.title = title
        self.chapterOffset = chapterOffset
    }

    public enum Columns: String, ColumnExpression {
        case id, trackerId, sourceId, mangaId, title, chapterOffset
    }
}

extension TrackRecord {
    public var mangaID: MangaID {
        MangaID(sourceKey: sourceId, mangaKey: mangaId)
    }

    public func toDTO() -> TrackDTO {
        TrackDTO(
            remoteId: id,
            trackerId: trackerId,
            mangaId: mangaID,
            title: title,
            chapterOffset: chapterOffset
        )
    }

    public static func from(dto: TrackDTO) -> TrackRecord {
        TrackRecord(
            id: dto.remoteId,
            trackerId: dto.trackerId,
            sourceId: dto.mangaId.sourceID.rawValue,
            mangaId: dto.mangaId.mangaKey,
            title: dto.title,
            chapterOffset: dto.chapterOffset
        )
    }
}
