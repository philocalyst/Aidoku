//
//  MangaDTO.swift
//  AidokuDomain
//

import Foundation

/// Platform-agnostic manga / series metadata.
public struct MangaDTO: Hashable, Codable, Sendable, Identifiable {
    public var id: MangaID
    public var title: String
    public var author: String?
    public var artist: String?
    public var description: String?
    public var tags: [String]
    public var coverURL: String?
    public var url: String?
    public var status: PublishingStatus
    public var contentRating: ContentRating
    public var viewer: ReadingMode
    public var updateStrategy: UpdateStrategy
    public var nextUpdateTime: Date?
    /// Packed chapter list sort/filter flags (`ChapterFlagMask`).
    public var chapterFlags: Int
    public var langFilter: String?
    public var scanlatorFilter: [String]
    public var editedKeys: EditedKeys

    public init(
        id: MangaID,
        title: String,
        author: String? = nil,
        artist: String? = nil,
        description: String? = nil,
        tags: [String] = [],
        coverURL: String? = nil,
        url: String? = nil,
        status: PublishingStatus = .unknown,
        contentRating: ContentRating = .safe,
        viewer: ReadingMode = .unknown,
        updateStrategy: UpdateStrategy = .always,
        nextUpdateTime: Date? = nil,
        chapterFlags: Int = 0,
        langFilter: String? = nil,
        scanlatorFilter: [String] = [],
        editedKeys: EditedKeys = []
    ) {
        self.id = id
        self.title = title
        self.author = author
        self.artist = artist
        self.description = description
        self.tags = tags
        self.coverURL = coverURL
        self.url = url
        self.status = status
        self.contentRating = contentRating
        self.viewer = viewer
        self.updateStrategy = updateStrategy
        self.nextUpdateTime = nextUpdateTime
        self.chapterFlags = chapterFlags
        self.langFilter = langFilter
        self.scanlatorFilter = scanlatorFilter
        self.editedKeys = editedKeys
    }

    public var sourceKey: String { id.sourceKey }
    public var mangaKey: String { id.mangaKey }

    /// Authors split on comma separators.
    public var authors: [String] {
        author?.splitCommaSeparated() ?? []
    }

    /// Artists split on comma separators.
    public var artists: [String] {
        artist?.splitCommaSeparated() ?? []
    }

    /// Merge non-nil fields from `other` onto this value.
    public func merging(with other: MangaDTO) -> MangaDTO {
        var copy = self
        if !other.title.isEmpty { copy.title = other.title }
        copy.author = other.author ?? copy.author
        copy.artist = other.artist ?? copy.artist
        copy.description = other.description ?? copy.description
        if !other.tags.isEmpty { copy.tags = other.tags }
        copy.coverURL = other.coverURL ?? copy.coverURL
        copy.url = other.url ?? copy.url
        copy.status = other.status
        copy.contentRating = other.contentRating
        copy.viewer = other.viewer
        copy.updateStrategy = other.updateStrategy
        copy.nextUpdateTime = other.nextUpdateTime ?? copy.nextUpdateTime
        copy.chapterFlags = other.chapterFlags
        copy.langFilter = other.langFilter ?? copy.langFilter
        if !other.scanlatorFilter.isEmpty { copy.scanlatorFilter = other.scanlatorFilter }
        copy.editedKeys = other.editedKeys
        return copy
    }
}

/// Lightweight list-row summary of a series.
public struct MangaInfo: Hashable, Codable, Sendable, Identifiable {
    public var id: MangaID
    public var title: String?
    public var author: String?
    public var coverURL: String?
    public var url: String?
    public var unread: Int
    public var downloads: Int

    public init(
        id: MangaID,
        title: String? = nil,
        author: String? = nil,
        coverURL: String? = nil,
        url: String? = nil,
        unread: Int = 0,
        downloads: Int = 0
    ) {
        self.id = id
        self.title = title
        self.author = author
        self.coverURL = coverURL
        self.url = url
        self.unread = unread
        self.downloads = downloads
    }

    public func toMangaDTO() -> MangaDTO {
        MangaDTO(
            id: id,
            title: title ?? "",
            author: author,
            coverURL: coverURL,
            url: url
        )
    }
}

/// Paginated manga list result from a source listing or search.
public struct MangaPageResult: Hashable, Codable, Sendable {
    public var entries: [MangaDTO]
    public var hasNextPage: Bool

    public init(entries: [MangaDTO], hasNextPage: Bool) {
        self.entries = entries
        self.hasNextPage = hasNextPage
    }
}

extension String {
    /// Split on commas and trim whitespace; drop empty components.
    func splitCommaSeparated() -> [String] {
        components(separatedBy: ",")
            .compactMap {
                let trimmed = $0.trimmingCharacters(in: .whitespacesAndNewlines)
                return trimmed.isEmpty ? nil : trimmed
            }
    }
}
