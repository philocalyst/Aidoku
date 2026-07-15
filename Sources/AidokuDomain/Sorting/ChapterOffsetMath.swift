//
//  ChapterOffsetMath.swift
//  AidokuDomain
//
//  Tracker sync chapter/volume offset helpers (pure, testable).
//

/// How chapter titles are displayed / mapped for tracker progress.
public enum ChapterTitleDisplayMode: Int, Codable, Sendable, CaseIterable, Hashable {
    case `default` = 0
    case chapterNumber = 1
    case volumeNumber = 2
}

/// Pure math for mapping local chapter progress to tracker remote progress.
public enum ChapterOffsetMath: Sendable {
    /// Applies a chapter offset for tracker updates (no clamping).
    public static func trackerChapter(
        localChapter: Float?,
        offset: Int
    ) -> Float? {
        guard let localChapter else { return nil }
        return localChapter + Float(offset)
    }

    /// Inverse: convert tracker chapter progress back to local chapter number.
    public static func localChapter(
        trackerChapter: Float?,
        offset: Int
    ) -> Float? {
        guard let trackerChapter else { return nil }
        return trackerChapter - Float(offset)
    }

    /// Applies offset with floor at 0 and optional max clamp (matches `TrackerManager.applyChapterOffset`).
    public static func applyChapterOffset(
        to chapter: Float,
        offset: Int,
        maxChapters: Int? = nil
    ) -> Float {
        var adjusted = chapter + Float(offset)
        adjusted = max(0, adjusted)
        if let maxChapters {
            adjusted = min(adjusted, Float(maxChapters))
        }
        return adjusted
    }

    /// Optional wrapper around non-optional offset application.
    public static func applyChapterOffset(
        to chapter: Float?,
        offset: Int,
        maxChapters: Int? = nil
    ) -> Float? {
        guard let chapter else { return nil }
        let adjusted = chapter + Float(offset)
        let floored = max(0 as Float, adjusted)
        if let maxChapters {
            return min(floored, Float(maxChapters))
        }
        return floored
    }

    /// Selects the progress value (chapter vs volume) based on display mode.
    public static func progressValue(
        chapter: Float?,
        volume: Float?,
        mode: ChapterTitleDisplayMode
    ) -> Float? {
        switch mode {
        case .default, .chapterNumber:
            return chapter ?? volume
        case .volumeNumber:
            return volume ?? chapter
        }
    }

    /// Tracker-bound progress from local chapter/volume + offset + mode.
    public static func trackerProgress(
        chapter: Float?,
        volume: Float?,
        offset: Int,
        mode: ChapterTitleDisplayMode,
        maxChapters: Int? = nil
    ) -> Float? {
        guard let local = progressValue(chapter: chapter, volume: volume, mode: mode) else {
            return nil
        }
        let adjusted = local + Float(offset)
        let floored = max(0 as Float, adjusted)
        if let maxChapters {
            return min(floored, Float(maxChapters))
        }
        return floored
    }
}
