//
//  MangaUpdate.swift
//  AidokuDomain
//

import Foundation

/// A newly discovered chapter shown in the Updates feed.
public struct MangaUpdate: Hashable, Codable, Sendable, Identifiable {
    public var id: ChapterID { chapterID }

    public var chapterID: ChapterID
    public var date: Date
    public var viewed: Bool

    public init(
        chapterID: ChapterID,
        date: Date = .now,
        viewed: Bool = false
    ) {
        self.chapterID = chapterID
        self.date = date
        self.viewed = viewed
    }

    public var mangaID: MangaID { chapterID.mangaID }
}
