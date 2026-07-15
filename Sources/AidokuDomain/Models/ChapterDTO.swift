//
//  ChapterDTO.swift
//  AidokuDomain
//

import Foundation

/// Platform-agnostic chapter metadata.
public struct ChapterDTO: Hashable, Codable, Sendable, Identifiable {
    public var id: ChapterID
    public var title: String?
    public var chapterNumber: Float?
    public var volumeNumber: Float?
    public var language: String
    public var scanlators: [String]
    public var dateUploaded: Date?
    public var sourceOrder: Int
    public var locked: Bool
    public var thumbnailURL: String?
    public var url: String?

    public init(
        id: ChapterID,
        title: String? = nil,
        chapterNumber: Float? = nil,
        volumeNumber: Float? = nil,
        language: String = "en",
        scanlators: [String] = [],
        dateUploaded: Date? = nil,
        sourceOrder: Int = 0,
        locked: Bool = false,
        thumbnailURL: String? = nil,
        url: String? = nil
    ) {
        self.id = id
        self.title = title.flatMap { $0.isEmpty ? nil : $0 }
        self.chapterNumber = chapterNumber
        self.volumeNumber = volumeNumber
        self.language = language
        self.scanlators = scanlators
        self.dateUploaded = dateUploaded
        self.sourceOrder = sourceOrder
        self.locked = locked
        self.thumbnailURL = thumbnailURL
        self.url = url.flatMap { $0.isEmpty ? nil : $0 }
    }

    /// Convenience for legacy single-string scanlator storage.
    public init(
        id: ChapterID,
        title: String? = nil,
        chapterNumber: Float? = nil,
        volumeNumber: Float? = nil,
        language: String = "en",
        scanlator: String?,
        dateUploaded: Date? = nil,
        sourceOrder: Int = 0,
        locked: Bool = false,
        thumbnailURL: String? = nil,
        url: String? = nil
    ) {
        self.init(
            id: id,
            title: title,
            chapterNumber: chapterNumber,
            volumeNumber: volumeNumber,
            language: language,
            scanlators: scanlator?.splitCommaSeparated() ?? [],
            dateUploaded: dateUploaded,
            sourceOrder: sourceOrder,
            locked: locked,
            thumbnailURL: thumbnailURL,
            url: url
        )
    }

    public var mangaID: MangaID { id.mangaID }
    public var sourceKey: String { id.sourceKey }
    public var mangaKey: String { id.mangaKey }
    public var chapterKey: String { id.chapterKey }

    /// Joined scanlator string for backup / legacy storage.
    public var scanlator: String? {
        scanlators.isEmpty ? nil : scanlators.joined(separator: ", ")
    }

    /// Build a display title: `Vol.X Ch.X - Title` (format strings left to UI layer).
    public func displayComponents(mode: ChapterTitleDisplayMode = .default) -> ChapterDisplayComponents {
        switch mode {
        case .chapterNumber:
            return ChapterDisplayComponents(
                volume: nil,
                chapter: chapterNumber,
                title: nil,
                fallbackUntitled: chapterNumber == nil
            )
        case .volumeNumber:
            return ChapterDisplayComponents(
                volume: volumeNumber,
                chapter: nil,
                title: nil,
                fallbackUntitled: volumeNumber == nil
            )
        case .default:
            if volumeNumber == nil && (title?.isEmpty ?? true) {
                return ChapterDisplayComponents(
                    volume: nil,
                    chapter: chapterNumber,
                    title: nil,
                    fallbackUntitled: chapterNumber == nil
                )
            }
            if chapterNumber == nil && title == nil, let volumeNumber {
                return ChapterDisplayComponents(
                    volume: volumeNumber,
                    chapter: nil,
                    title: nil,
                    fallbackUntitled: false
                )
            }
            return ChapterDisplayComponents(
                volume: volumeNumber,
                chapter: chapterNumber,
                title: title.flatMap { $0.isEmpty ? nil : $0 },
                fallbackUntitled: volumeNumber == nil && chapterNumber == nil && (title?.isEmpty ?? true)
            )
        }
    }
}

/// Localized-format-agnostic pieces of a chapter title.
public struct ChapterDisplayComponents: Hashable, Sendable {
    public var volume: Float?
    public var chapter: Float?
    public var title: String?
    /// True when no numbers/title are available.
    public var fallbackUntitled: Bool

    public init(volume: Float?, chapter: Float?, title: String?, fallbackUntitled: Bool) {
        self.volume = volume
        self.chapter = chapter
        self.title = title
        self.fallbackUntitled = fallbackUntitled
    }
}
