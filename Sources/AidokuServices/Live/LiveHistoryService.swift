//
//  LiveHistoryService.swift
//  AidokuServices
//
//  GRDB-backed reading history facade.
//

import AidokuDomain
import AidokuPersistence
import Foundation

/// Production `HistoryServing` implementation over `AppDatabase`.
public actor LiveHistoryService: HistoryServing {
    private let database: AppDatabase
    private let eventBus: AppEventBus

    public init(database: AppDatabase, eventBus: AppEventBus) {
        self.database = database
        self.eventBus = eventBus
    }

    public func progress(for chapter: ChapterID) async throws -> ReadingProgress? {
        do {
            guard let row = try database.history.get(id: chapter) else { return nil }
            return ReadingProgress(
                page: row.completed ? -1 : row.progress,
                totalPages: row.total > 0 ? row.total : nil,
                scrollPosition: row.scrollPosition,
                date: row.dateRead,
                completed: row.completed
            )
        } catch {
            throw AidokuError.persistence(String(describing: error))
        }
    }

    public func history(for manga: MangaID) async throws -> [ChapterHistoryEntry] {
        do {
            let rows = try database.history.getForManga(
                sourceId: manga.sourceKey,
                mangaId: manga.mangaKey
            )
            return rows.map { Self.mapRow($0) }
                .sorted { $0.progress.date > $1.progress.date }
        } catch {
            throw AidokuError.persistence(String(describing: error))
        }
    }

    public func recentHistory(limit: Int?) async throws -> [ChapterHistoryEntry] {
        do {
            let rows: [HistoryDTO]
            if let limit {
                rows = try database.history.getRecent(limit: limit)
            } else {
                rows = try database.history.getAll()
            }
            return rows.map { Self.mapRow($0) }
                .sorted { $0.progress.date > $1.progress.date }
        } catch {
            throw AidokuError.persistence(String(describing: error))
        }
    }

    public func setProgress(for chapter: ChapterID, progress: ReadingProgress) async throws {
        do {
            try database.history.setProgress(
                progress.completed ? -1 : progress.page,
                sourceId: chapter.sourceKey,
                mangaId: chapter.mangaKey,
                chapterId: chapter.chapterKey,
                totalPages: progress.totalPages,
                scrollPosition: progress.scrollPosition,
                dateRead: progress.date,
                completed: progress.completed
            )
            await eventBus.publish(.historyChanged(chapter.mangaID))
        } catch {
            throw AidokuError.persistence(String(describing: error))
        }
    }

    public func markRead(chapters: [ChapterID], date: Date) async throws {
        do {
            try database.history.setCompleted(ids: chapters, date: date)
            let mangas = Set(chapters.map(\.mangaID))
            if mangas.count == 1, let only = mangas.first {
                await eventBus.publish(.historyChanged(only))
            } else {
                await eventBus.publish(.historyChanged(nil))
            }
        } catch {
            throw AidokuError.persistence(String(describing: error))
        }
    }

    public func removeHistory(for manga: MangaID) async throws {
        do {
            try database.history.remove(sourceId: manga.sourceKey, mangaId: manga.mangaKey)
            await eventBus.publish(.historyChanged(manga))
        } catch {
            throw AidokuError.persistence(String(describing: error))
        }
    }

    public func removeHistory(chapters: [ChapterID]) async throws {
        do {
            try database.history.remove(ids: chapters)
            await eventBus.publish(.historyChanged(nil))
        } catch {
            throw AidokuError.persistence(String(describing: error))
        }
    }

    private static func mapRow(_ row: HistoryDTO) -> ChapterHistoryEntry {
        ChapterHistoryEntry(
            chapterID: row.id,
            progress: ReadingProgress(
                page: row.completed ? -1 : row.progress,
                totalPages: row.total > 0 ? row.total : nil,
                scrollPosition: row.scrollPosition,
                date: row.dateRead,
                completed: row.completed
            )
        )
    }
}
