//
//  Download.swift
//  AidokuDownloads
//

import AidokuDomain
import Foundation

/// Lightweight manga payload persisted with the download queue.
public struct DownloadManga: Codable, Sendable, Hashable {
    public var sourceKey: String
    public var key: String
    public var title: String
    public var cover: String?

    public init(sourceKey: String, key: String, title: String, cover: String? = nil) {
        self.sourceKey = sourceKey
        self.key = key
        self.title = title
        self.cover = cover
    }

    public var mangaID: MangaID {
        MangaID(sourceKey: sourceKey, mangaKey: key)
    }

    public init(dto: MangaDTO) {
        self.sourceKey = dto.id.sourceID.rawValue
        self.key = dto.id.mangaKey
        self.title = dto.title
        self.cover = dto.coverURL
    }
}

/// Lightweight chapter payload persisted with the download queue.
public struct DownloadChapter: Codable, Sendable, Hashable {
    public var key: String
    public var title: String?
    public var chapterNumber: Float?
    public var volumeNumber: Float?
    public var dateUploaded: Date?

    public init(
        key: String,
        title: String? = nil,
        chapterNumber: Float? = nil,
        volumeNumber: Float? = nil,
        dateUploaded: Date? = nil
    ) {
        self.key = key
        self.title = title
        self.chapterNumber = chapterNumber
        self.volumeNumber = volumeNumber
        self.dateUploaded = dateUploaded
    }

    public init(dto: ChapterDTO) {
        self.key = dto.id.chapterKey
        self.title = dto.title
        self.chapterNumber = dto.chapterNumber
        self.volumeNumber = dto.volumeNumber
        self.dateUploaded = dto.dateUploaded
    }
}

/// Wire-compatible chapter identity used in the download queue (`sourceKey` / `mangaKey` / `chapterKey`).
public struct DownloadChapterIdentifier: Hashable, Equatable, Codable, Sendable, CustomStringConvertible {
    public let sourceKey: String
    public let mangaKey: String
    public let chapterKey: String

    public init(sourceKey: String, mangaKey: String, chapterKey: String) {
        self.sourceKey = sourceKey
        self.mangaKey = mangaKey
        self.chapterKey = chapterKey
    }

    public var mangaIdentifier: DownloadMangaIdentifier {
        DownloadMangaIdentifier(sourceKey: sourceKey, mangaKey: mangaKey)
    }

    public var chapterID: ChapterID {
        ChapterID(sourceKey: sourceKey, mangaKey: mangaKey, chapterKey: chapterKey)
    }

    public init(_ id: ChapterID) {
        self.sourceKey = id.sourceID.rawValue
        self.mangaKey = id.mangaKey
        self.chapterKey = id.chapterKey
    }

    public var description: String {
        "\(sourceKey).\(mangaKey).\(chapterKey)"
    }
}

public struct DownloadMangaIdentifier: Hashable, Equatable, Codable, Sendable, CustomStringConvertible {
    public let sourceKey: String
    public let mangaKey: String

    public init(sourceKey: String, mangaKey: String) {
        self.sourceKey = sourceKey
        self.mangaKey = mangaKey
    }

    public var mangaID: MangaID {
        MangaID(sourceKey: sourceKey, mangaKey: mangaKey)
    }

    public init(_ id: MangaID) {
        self.sourceKey = id.sourceID.rawValue
        self.mangaKey = id.mangaKey
    }

    public var description: String {
        "\(sourceKey).\(mangaKey)"
    }
}

/// A queued / active chapter download.
public struct Download: Equatable, Sendable, Codable, Identifiable {
    public var mangaIdentifier: DownloadMangaIdentifier { chapterIdentifier.mangaIdentifier }
    public let chapterIdentifier: DownloadChapterIdentifier

    public var status: DownloadStatus
    public var progress: Int
    public var total: Int

    public var manga: DownloadManga
    public var chapter: DownloadChapter

    public var id: DownloadChapterIdentifier { chapterIdentifier }

    public init(
        chapterIdentifier: DownloadChapterIdentifier,
        status: DownloadStatus = .queued,
        progress: Int = 0,
        total: Int = 0,
        manga: DownloadManga,
        chapter: DownloadChapter
    ) {
        self.chapterIdentifier = chapterIdentifier
        self.status = status
        self.progress = progress
        self.total = total
        self.manga = manga
        self.chapter = chapter
    }

    public static func == (lhs: Download, rhs: Download) -> Bool {
        lhs.chapterIdentifier == rhs.chapterIdentifier
    }

    public static func from(
        manga: DownloadManga,
        chapter: DownloadChapter,
        status: DownloadStatus = .queued
    ) -> Download {
        Download(
            chapterIdentifier: DownloadChapterIdentifier(
                sourceKey: manga.sourceKey,
                mangaKey: manga.key,
                chapterKey: chapter.key
            ),
            status: status,
            manga: manga,
            chapter: chapter
        )
    }
}
