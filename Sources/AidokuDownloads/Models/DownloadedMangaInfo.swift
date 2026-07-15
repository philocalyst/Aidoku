//
//  DownloadedMangaInfo.swift
//  AidokuDownloads
//

import AidokuDomain
import Foundation

/// Information about a downloaded manga with metadata and size details.
public struct DownloadedMangaInfo: Identifiable, Hashable, Sendable {
    public let id: String
    public let sourceId: String
    public let mangaId: String
    public let directoryMangaId: String
    public let title: String?
    public let coverUrl: String?
    public let totalSize: Int64
    public let chapterCount: Int
    public let isInLibrary: Bool

    public var mangaIdentifier: DownloadMangaIdentifier {
        .init(sourceKey: sourceId, mangaKey: mangaId)
    }

    public var mangaID: MangaID {
        MangaID(sourceKey: sourceId, mangaKey: mangaId)
    }

    public var displayTitle: String {
        title ?? mangaId
    }

    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file)
    }

    public init(
        sourceId: String,
        mangaId: String,
        directoryMangaId: String? = nil,
        title: String? = nil,
        coverUrl: String? = nil,
        totalSize: Int64,
        chapterCount: Int,
        isInLibrary: Bool = false
    ) {
        self.id = "\(sourceId)_\(mangaId)"
        self.sourceId = sourceId
        self.mangaId = mangaId
        self.directoryMangaId = directoryMangaId ?? mangaId
        self.title = title
        self.coverUrl = coverUrl
        self.totalSize = totalSize
        self.chapterCount = chapterCount
        self.isInLibrary = isInLibrary
    }
}

/// Information about a downloaded chapter with size details.
public struct DownloadedChapterInfo: Identifiable, Hashable, Sendable {
    public let id: String
    public let chapterId: String
    public let title: String?
    public let chapterNumber: Float?
    public let volumeNumber: Float?
    public let size: Int64
    public let downloadDate: Date?

    public var displayTitle: String {
        switch (volumeNumber, chapterNumber, title) {
        case (.some(let volumeNum), nil, nil):
            return String(format: "Volume %g", volumeNum)
        case (nil, .some(let chapterNum), nil):
            return String(format: "Chapter %g", chapterNum)
        case (nil, nil, .some(let chapterTitle)):
            return chapterTitle
        default:
            var parts: [String] = []
            if let volumeNumber {
                parts.append(String(format: "Vol.%g", volumeNumber))
            }
            if let chapterNumber {
                parts.append(String(format: "Ch.%g", chapterNumber))
            }
            if let title {
                parts.append("-")
                parts.append(title)
            }
            if parts.isEmpty {
                return chapterId
            }
            return parts.joined(separator: " ")
        }
    }

    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }

    public init(
        chapterId: String,
        title: String? = nil,
        chapterNumber: Float? = nil,
        volumeNumber: Float? = nil,
        size: Int64,
        downloadDate: Date? = nil
    ) {
        self.id = chapterId
        self.chapterId = chapterId
        self.title = title
        self.chapterNumber = chapterNumber
        self.volumeNumber = volumeNumber
        self.size = size
        self.downloadDate = downloadDate
    }
}
