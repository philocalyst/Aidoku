//
//  BackupTrackItem.swift
//  AidokuDomain
//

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

    public func toTrackLink() -> TrackLink {
        TrackLink(
            id: id,
            trackerID: TrackerID(trackerId),
            mangaID: MangaID(sourceKey: sourceId, mangaKey: mangaId),
            title: title,
            chapterOffset: chapterOffset ?? 0
        )
    }

    public init(from link: TrackLink) {
        self.init(
            id: link.id,
            trackerId: link.trackerID.rawValue,
            mangaId: link.mangaKey,
            sourceId: link.sourceKey,
            title: link.title,
            chapterOffset: link.chapterOffset == 0 ? nil : link.chapterOffset
        )
    }
}
