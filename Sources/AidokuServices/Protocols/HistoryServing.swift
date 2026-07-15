//
//  HistoryServing.swift
//  AidokuServices
//

import AidokuDomain
import Foundation

/// Reading history and per-chapter progress.
public protocol HistoryServing: Sendable {
    func progress(for chapter: ChapterID) async throws -> ReadingProgress?
    func history(for manga: MangaID) async throws -> [ChapterHistoryEntry]
    /// Global recent history across all titles, newest first.
    func recentHistory(limit: Int?) async throws -> [ChapterHistoryEntry]
    func setProgress(for chapter: ChapterID, progress: ReadingProgress) async throws
    func markRead(chapters: [ChapterID], date: Date) async throws
    func removeHistory(for manga: MangaID) async throws
    func removeHistory(chapters: [ChapterID]) async throws
}

public extension HistoryServing {
    func recentHistory(limit: Int?) async throws -> [ChapterHistoryEntry] {
        // Default: empty — concrete stores override with full indexes.
        _ = limit
        return []
    }
}
