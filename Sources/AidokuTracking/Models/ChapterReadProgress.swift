//
//  ChapterReadProgress.swift
//  AidokuTracking
//

import AidokuDomain
import Foundation

public struct ChapterReadProgress: Codable, Sendable, Hashable, Equatable {
    public let completed: Bool
    public let page: Int
    public var date: Date?

    public init(completed: Bool, page: Int, date: Date? = nil) {
        self.completed = completed
        self.page = page
        self.date = date
    }
}

public struct PageTrackUpdate: Codable, Sendable, Hashable, Equatable {
    public let trackerId: String
    public let trackId: String
    public let chapterKey: String
    public let chapterNumber: Float?
    public let volumeNumber: Float?
    public let progress: ChapterReadProgress
    public var failCount: Int

    public init(
        trackerId: String,
        trackId: String,
        chapter: ChapterDTO,
        progress: ChapterReadProgress,
        failCount: Int = 0
    ) {
        self.trackerId = trackerId
        self.trackId = trackId
        self.chapterKey = chapter.id.chapterKey
        self.chapterNumber = chapter.chapterNumber
        self.volumeNumber = chapter.volumeNumber
        self.progress = progress
        self.failCount = failCount
    }

    public init(
        trackerId: String,
        trackId: String,
        chapterKey: String,
        chapterNumber: Float? = nil,
        volumeNumber: Float? = nil,
        progress: ChapterReadProgress,
        failCount: Int = 0
    ) {
        self.trackerId = trackerId
        self.trackId = trackId
        self.chapterKey = chapterKey
        self.chapterNumber = chapterNumber
        self.volumeNumber = volumeNumber
        self.progress = progress
        self.failCount = failCount
    }

    public func asChapterDTO(sourceKey: String, mangaKey: String) -> ChapterDTO {
        ChapterDTO(
            id: ChapterID(sourceKey: sourceKey, mangaKey: mangaKey, chapterKey: chapterKey),
            chapterNumber: chapterNumber,
            volumeNumber: volumeNumber
        )
    }
}

public struct PageTrackingState: Codable, Sendable, Equatable {
    public var pendingPageUpdates: [PageTrackUpdate]

    public init(pendingPageUpdates: [PageTrackUpdate] = []) {
        self.pendingPageUpdates = pendingPageUpdates
    }
}
