//
//  ChapterID.swift
//  AidokuDomain
//

/// Composite identity for a chapter: `(source, manga, chapter key)`.
public struct ChapterID: Hashable, Equatable, Codable, Sendable, CustomStringConvertible {
    public let sourceID: SourceID
    public let mangaKey: String
    public let chapterKey: String

    public init(sourceID: SourceID, mangaKey: String, chapterKey: String) {
        self.sourceID = sourceID
        self.mangaKey = mangaKey
        self.chapterKey = chapterKey
    }

    public init(sourceKey: String, mangaKey: String, chapterKey: String) {
        self.sourceID = SourceID(sourceKey)
        self.mangaKey = mangaKey
        self.chapterKey = chapterKey
    }

    public init(mangaID: MangaID, chapterKey: String) {
        self.sourceID = mangaID.sourceID
        self.mangaKey = mangaID.mangaKey
        self.chapterKey = chapterKey
    }

    public var mangaID: MangaID {
        MangaID(sourceID: sourceID, mangaKey: mangaKey)
    }

    public var sourceKey: String { sourceID.rawValue }

    /// Dot-joined form used for cache keys and logging: `source.manga.chapter`.
    public var description: String {
        "\(sourceID.rawValue).\(mangaKey).\(chapterKey)"
    }
}
