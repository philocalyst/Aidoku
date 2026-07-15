//
//  InMemoryDownloadService.swift
//  AidokuServices
//

import AidokuDomain
import Foundation

public actor InMemoryDownloadService: DownloadServing {
    private var items: [ChapterID: DownloadState] = [:]
    private var paused = false
    private let eventBus: AppEventBus

    public init(eventBus: AppEventBus) {
        self.eventBus = eventBus
    }

    public func queue(chapters: [ChapterID]) async throws {
        for chapter in chapters {
            items[chapter] = .queued
            await eventBus.publish(.download(.queued(chapter)))
        }
        // Simulate immediate finish for in-memory / preview usage.
        if !paused {
            for chapter in chapters {
                items[chapter] = .finished
                await eventBus.publish(.download(.finished(chapter)))
            }
        }
    }

    public func cancel(chapters: [ChapterID]) async throws {
        for chapter in chapters {
            items[chapter] = .cancelled
            await eventBus.publish(.download(.cancelled(chapter)))
        }
    }

    public func pause() async throws {
        paused = true
        await eventBus.publish(.download(.paused))
    }

    public func resume() async throws {
        paused = false
        await eventBus.publish(.download(.resumed))
        for (chapter, state) in items where state == .queued {
            items[chapter] = .finished
            await eventBus.publish(.download(.finished(chapter)))
        }
    }

    public func state(for chapter: ChapterID) async throws -> DownloadState {
        items[chapter] ?? .none
    }

    public func downloads() async throws -> [DownloadDescriptor] {
        items.map { DownloadDescriptor(chapterID: $0.key, state: $0.value) }
    }

    public func removeDownload(for chapter: ChapterID) async throws {
        items[chapter] = nil
    }
}
