//
//  DownloadedMangaInfo.swift
//  AidokuDomain
//

import Foundation

/// Summary of on-disk downloads for one series.
public struct DownloadedMangaInfo: Hashable, Codable, Sendable, Identifiable {
    public var id: String { "\(mangaID.sourceKey)_\(mangaID.mangaKey)" }

    public var mangaID: MangaID
    /// Sanitized directory name on disk (may differ from manga key).
    public var directoryMangaID: String
    public var title: String?
    public var coverURL: String?
    public var totalSize: Int64
    public var chapterCount: Int
    public var isInLibrary: Bool

    public init(
        mangaID: MangaID,
        directoryMangaID: String? = nil,
        title: String? = nil,
        coverURL: String? = nil,
        totalSize: Int64,
        chapterCount: Int,
        isInLibrary: Bool
    ) {
        self.mangaID = mangaID
        self.directoryMangaID = directoryMangaID ?? mangaID.mangaKey
        self.title = title
        self.coverURL = coverURL
        self.totalSize = totalSize
        self.chapterCount = chapterCount
        self.isInLibrary = isInLibrary
    }

    public var displayTitle: String { title ?? mangaID.mangaKey }

    public func toMangaDTO() -> MangaDTO {
        MangaDTO(id: mangaID, title: title ?? "", coverURL: coverURL)
    }
}

/// Summary of a single downloaded chapter on disk.
public struct DownloadedChapterInfo: Hashable, Codable, Sendable, Identifiable {
    public var id: String { chapterKey }

    public var chapterKey: String
    public var title: String?
    public var chapterNumber: Float?
    public var volumeNumber: Float?
    public var size: Int64
    public var downloadDate: Date?

    public init(
        chapterKey: String,
        title: String? = nil,
        chapterNumber: Float? = nil,
        volumeNumber: Float? = nil,
        size: Int64,
        downloadDate: Date? = nil
    ) {
        self.chapterKey = chapterKey
        self.title = title
        self.chapterNumber = chapterNumber
        self.volumeNumber = volumeNumber
        self.size = size
        self.downloadDate = downloadDate
    }

    public func toChapterDTO(mangaID: MangaID) -> ChapterDTO {
        ChapterDTO(
            id: ChapterID(mangaID: mangaID, chapterKey: chapterKey),
            title: title,
            chapterNumber: chapterNumber,
            volumeNumber: volumeNumber,
            dateUploaded: downloadDate
        )
    }
}
