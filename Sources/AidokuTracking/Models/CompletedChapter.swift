//
//  CompletedChapter.swift
//  AidokuTracking
//

import Foundation

/// Minimal chapter payload for `TrackerService.setCompleted`.
public struct CompletedChapter: Sendable, Hashable, Equatable {
    public let sourceKey: String
    public let mangaKey: String
    public let chapterKey: String
    public let chapterNumber: Float?
    public let volumeNumber: Float?

    public init(
        sourceKey: String,
        mangaKey: String,
        chapterKey: String,
        chapterNumber: Float? = nil,
        volumeNumber: Float? = nil
    ) {
        self.sourceKey = sourceKey
        self.mangaKey = mangaKey
        self.chapterKey = chapterKey
        self.chapterNumber = chapterNumber
        self.volumeNumber = volumeNumber
    }
}
