//
//  HistoryProvider.swift
//  AidokuTracking
//

import AidokuDomain
import Foundation

/// Bridge to local reading history (implemented by persistence layer).
public protocol HistoryProvider: Sendable {
    func highestReadNumber(sourceKey: String, mangaKey: String) async -> Float?
    func earliestReadDate(sourceKey: String, mangaKey: String) async -> Date?
    func chapters(sourceKey: String, mangaKey: String) async -> [ChapterDTO]
    func addHistory(
        sourceKey: String,
        mangaKey: String,
        chapters: [ChapterDTO],
        skipTrackerId: String?
    ) async
    func applyPageProgress(
        sourceKey: String,
        mangaKey: String,
        progress: [String: ChapterReadProgress]
    ) async -> PageHistoryApplyResult
}

public struct PageHistoryApplyResult: Sendable {
    public let completedChapterKeys: [String]
    public let progressedPages: [String: Int]

    public init(completedChapterKeys: [String] = [], progressedPages: [String: Int] = [:]) {
        self.completedChapterKeys = completedChapterKeys
        self.progressedPages = progressedPages
    }
}

/// No-op history for isolated testing.
public struct EmptyHistoryProvider: HistoryProvider {
    public init() {}

    public func highestReadNumber(sourceKey: String, mangaKey: String) async -> Float? { nil }
    public func earliestReadDate(sourceKey: String, mangaKey: String) async -> Date? { nil }
    public func chapters(sourceKey: String, mangaKey: String) async -> [ChapterDTO] { [] }
    public func addHistory(
        sourceKey: String,
        mangaKey: String,
        chapters: [ChapterDTO],
        skipTrackerId: String?
    ) async {}
    public func applyPageProgress(
        sourceKey: String,
        mangaKey: String,
        progress: [String: ChapterReadProgress]
    ) async -> PageHistoryApplyResult {
        .init()
    }
}
