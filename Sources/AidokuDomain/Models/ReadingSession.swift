//
//  ReadingSession.swift
//  AidokuDomain
//

import Foundation

/// A timed reading session for insights / stats.
public struct ReadingSession: Hashable, Codable, Sendable, Identifiable {
    public var id: String {
        "\(chapterID.description).\(startDate.timeIntervalSince1970)"
    }

    public var chapterID: ChapterID
    public var pagesRead: Int
    public var startDate: Date
    public var endDate: Date

    public init(
        chapterID: ChapterID,
        pagesRead: Int,
        startDate: Date,
        endDate: Date
    ) {
        self.chapterID = chapterID
        self.pagesRead = pagesRead
        self.startDate = startDate
        self.endDate = endDate
    }

    public var mangaID: MangaID { chapterID.mangaID }

    public var duration: TimeInterval {
        max(0, endDate.timeIntervalSince(startDate))
    }

    public var durationHours: Double {
        duration / 3600
    }
}
