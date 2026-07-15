//
//  PersistenceHistoryProvider.swift
//  AidokuServices
//
//  HistoryProvider bridge for tracker sync.
//

import AidokuDomain
import AidokuPersistence
import AidokuTracking
import Foundation

/// Reads / writes reading history via GRDB for tracker progress sync.
public struct PersistenceHistoryProvider: HistoryProvider {
    private let database: AppDatabase

    public init(database: AppDatabase) {
        self.database = database
    }

    public func highestReadNumber(sourceKey: String, mangaKey: String) async -> Float? {
        guard let chapters = try? database.chapter.get(sourceId: sourceKey, mangaId: mangaKey) else {
            return nil
        }
        let history = (try? database.history.getForManga(sourceId: sourceKey, mangaId: mangaKey)) ?? []
        let completedKeys = Set(history.filter(\.completed).map(\.id.chapterKey))
        let numbers = chapters
            .filter { completedKeys.contains($0.id.chapterKey) }
            .compactMap(\.chapterNumber)
        return numbers.max()
    }

    public func earliestReadDate(sourceKey: String, mangaKey: String) async -> Date? {
        let history = (try? database.history.getForManga(sourceId: sourceKey, mangaId: mangaKey)) ?? []
        return history.map(\.dateRead).min()
    }

    public func chapters(sourceKey: String, mangaKey: String) async -> [ChapterDTO] {
        (try? database.chapter.get(sourceId: sourceKey, mangaId: mangaKey)) ?? []
    }

    public func addHistory(
        sourceKey: String,
        mangaKey: String,
        chapters: [ChapterDTO],
        skipTrackerId: String?
    ) async {
        _ = skipTrackerId
        let ids = chapters.map(\.id)
        try? database.history.setCompleted(ids: ids, date: Date())
    }

    public func applyPageProgress(
        sourceKey: String,
        mangaKey: String,
        progress: [String: ChapterReadProgress]
    ) async -> PageHistoryApplyResult {
        var completed: [String] = []
        var pages: [String: Int] = [:]
        for (chapterKey, value) in progress {
            let page = value.completed ? -1 : value.page
            try? database.history.setProgress(
                page,
                sourceId: sourceKey,
                mangaId: mangaKey,
                chapterId: chapterKey,
                dateRead: value.date ?? Date(),
                completed: value.completed
            )
            if value.completed {
                completed.append(chapterKey)
            } else {
                pages[chapterKey] = value.page
            }
        }
        return PageHistoryApplyResult(completedChapterKeys: completed, progressedPages: pages)
    }
}
