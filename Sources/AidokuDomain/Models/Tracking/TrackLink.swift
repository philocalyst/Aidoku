//
//  TrackLink.swift
//  AidokuDomain
//

/// A link between a local series and a tracker entry (formerly `TrackItem`).
public struct TrackLink: Hashable, Codable, Sendable, Identifiable {
    /// Tracker-side unique media id.
    public var id: String
    public var trackerID: TrackerID
    public var mangaID: MangaID
    public var title: String?
    public var state: TrackState?
    /// Integer offset applied when syncing chapter progress to the tracker.
    public var chapterOffset: Int

    public init(
        id: String,
        trackerID: TrackerID,
        mangaID: MangaID,
        title: String? = nil,
        state: TrackState? = nil,
        chapterOffset: Int = 0
    ) {
        self.id = id
        self.trackerID = trackerID
        self.mangaID = mangaID
        self.title = title
        self.state = state
        self.chapterOffset = chapterOffset
    }

    public var sourceKey: String { mangaID.sourceKey }
    public var mangaKey: String { mangaID.mangaKey }
}
