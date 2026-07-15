//
//  InMemoryHistoryService.swift
//  AidokuServices
//

import AidokuDomain
import Foundation

public actor InMemoryHistoryService: HistoryServing {
    private var store: [ChapterID: ReadingProgress] = [:]
    private let eventBus: AppEventBus

    public init(
        entries: [ChapterHistoryEntry] = [],
        eventBus: AppEventBus
    ) {
        self.store = Dictionary(uniqueKeysWithValues: entries.map { ($0.chapterID, $0.progress) })
        self.eventBus = eventBus
    }

    public func progress(for chapter: ChapterID) async throws -> ReadingProgress? {
        store[chapter]
    }

    public func history(for manga: MangaID) async throws -> [ChapterHistoryEntry] {
        store
            .filter { $0.key.mangaID == manga }
            .map { ChapterHistoryEntry(chapterID: $0.key, progress: $0.value) }
            .sorted { $0.progress.date > $1.progress.date }
    }

    public func recentHistory(limit: Int?) async throws -> [ChapterHistoryEntry] {
        var entries = store
            .map { ChapterHistoryEntry(chapterID: $0.key, progress: $0.value) }
            .sorted { $0.progress.date > $1.progress.date }
        if let limit, limit >= 0 {
            entries = Array(entries.prefix(limit))
        }
        return entries
    }

    public func setProgress(for chapter: ChapterID, progress: ReadingProgress) async throws {
        store[chapter] = progress
        await eventBus.publish(.historyChanged(chapter.mangaID))
    }

    public func markRead(chapters: [ChapterID], date: Date) async throws {
        for chapter in chapters {
            store[chapter] = ReadingProgress(page: -1, date: date, completed: true)
        }
        let mangas = Set(chapters.map(\.mangaID))
        if mangas.count == 1, let only = mangas.first {
            await eventBus.publish(.historyChanged(only))
        } else {
            await eventBus.publish(.historyChanged(nil))
        }
    }

    public func removeHistory(for manga: MangaID) async throws {
        store = store.filter { $0.key.mangaID != manga }
        await eventBus.publish(.historyChanged(manga))
    }

    public func removeHistory(chapters: [ChapterID]) async throws {
        for chapter in chapters {
            store[chapter] = nil
        }
        await eventBus.publish(.historyChanged(nil))
    }
}
