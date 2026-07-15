//
//  Download.swift
//  AidokuDomain
//

/// In-flight or queued chapter download.
public struct Download: Hashable, Codable, Sendable, Identifiable {
    public var id: ChapterID { chapterID }

    public var chapterID: ChapterID
    public var status: DownloadStatus
    public var progress: Int
    public var total: Int
    public var manga: MangaDTO
    public var chapter: ChapterDTO

    public init(
        chapterID: ChapterID,
        status: DownloadStatus = .queued,
        progress: Int = 0,
        total: Int = 0,
        manga: MangaDTO,
        chapter: ChapterDTO
    ) {
        self.chapterID = chapterID
        self.status = status
        self.progress = progress
        self.total = total
        self.manga = manga
        self.chapter = chapter
    }

    public var mangaID: MangaID { chapterID.mangaID }

    public var progressFraction: Double {
        guard total > 0 else { return 0 }
        return min(1, max(0, Double(progress) / Double(total)))
    }

    public static func from(
        manga: MangaDTO,
        chapter: ChapterDTO,
        status: DownloadStatus = .queued
    ) -> Download {
        Download(
            chapterID: chapter.id,
            status: status,
            manga: manga,
            chapter: chapter
        )
    }

    public static func == (lhs: Download, rhs: Download) -> Bool {
        lhs.chapterID == rhs.chapterID
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(chapterID)
    }
}
