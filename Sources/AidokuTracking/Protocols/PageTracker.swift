//
//  PageTracker.swift
//  AidokuTracking
//

import AidokuDomain
import Foundation

/// Tracker that syncs per-chapter page progress.
public protocol PageTracker: Tracker {
    /// Sets the read progress of a chapter.
    func setProgress(
        trackId: String,
        chapter: ChapterDTO,
        progress: ChapterReadProgress
    ) async throws

    /// Gets read progress for multiple chapters, keyed by chapter key.
    func getProgress(
        trackId: String,
        chapters: [ChapterDTO]
    ) async throws -> [String: ChapterReadProgress]
}
