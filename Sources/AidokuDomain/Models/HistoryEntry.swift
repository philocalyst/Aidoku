//
//  HistoryEntry.swift
//  AidokuDomain
//

import Foundation

/// A single reading-history row (one chapter progress event).
public struct HistoryEntry: Hashable, Codable, Sendable, Identifiable {
    public var id: ChapterID { chapterID }

    public var chapterID: ChapterID
    public var date: Date
    /// Current page (1-based), or `nil` if completed / unknown.
    public var currentPage: Int?
    public var totalPages: Int?
    /// When multiple chapters were read the same day, collapsed count.
    public var additionalEntryCount: Int?
    public var completed: Bool

    public init(
        chapterID: ChapterID,
        date: Date = .now,
        currentPage: Int? = nil,
        totalPages: Int? = nil,
        additionalEntryCount: Int? = nil,
        completed: Bool = false
    ) {
        self.chapterID = chapterID
        self.date = date
        self.currentPage = currentPage
        self.totalPages = totalPages
        self.additionalEntryCount = additionalEntryCount
        self.completed = completed
    }

    public var mangaID: MangaID { chapterID.mangaID }

    public var mangaCacheKey: String { mangaID.description }
    public var chapterCacheKey: String { chapterID.description }

    /// Progress fraction in `0...1`, if both page counts are known.
    public var progressFraction: Double? {
        guard let currentPage, let totalPages, totalPages > 0 else { return nil }
        return min(1, max(0, Double(currentPage) / Double(totalPages)))
    }
}

/// History grouped by calendar days ago (0 = today).
public struct HistorySection: Hashable, Codable, Sendable, Identifiable {
    public var id: Int { daysAgo }
    public var daysAgo: Int
    public var entries: [HistoryEntry]

    public init(daysAgo: Int, entries: [HistoryEntry] = []) {
        self.daysAgo = daysAgo
        self.entries = entries
    }
}

/// Pure helpers for grouping history into day sections.
public enum HistoryGrouping: Sendable {
    /// Group entries by whole days before `reference`, newest first.
    public static func sections(
        from entries: [HistoryEntry],
        reference: Date = .now,
        calendar: Calendar = .current
    ) -> [HistorySection] {
        let startOfToday = calendar.startOfDay(for: reference)
        var buckets: [Int: [HistoryEntry]] = [:]
        for entry in entries {
            let start = calendar.startOfDay(for: entry.date)
            let days = calendar.dateComponents([.day], from: start, to: startOfToday).day ?? 0
            buckets[max(0, days), default: []].append(entry)
        }
        return buckets.keys.sorted().map { day in
            let sorted = (buckets[day] ?? []).sorted { $0.date > $1.date }
            return HistorySection(daysAgo: day, entries: sorted)
        }
    }
}
