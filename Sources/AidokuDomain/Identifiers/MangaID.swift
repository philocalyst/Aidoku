//
//  MangaID.swift
//  AidokuDomain
//

/// Composite identity for a series: `(source, manga key)`.
public struct MangaID: Hashable, Equatable, Codable, Sendable, CustomStringConvertible {
    public let sourceID: SourceID
    public let mangaKey: String

    public init(sourceID: SourceID, mangaKey: String) {
        self.sourceID = sourceID
        self.mangaKey = mangaKey
    }

    public init(sourceKey: String, mangaKey: String) {
        self.sourceID = SourceID(sourceKey)
        self.mangaKey = mangaKey
    }

    /// Dot-joined form used for cache keys and logging: `source.manga`.
    public var description: String {
        "\(sourceID.rawValue).\(mangaKey)"
    }

    public var sourceKey: String { sourceID.rawValue }
}
