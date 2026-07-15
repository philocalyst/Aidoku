//
//  LiveTrackerService.swift
//  AidokuServices
//
//  Facade over AidokuTracking.TrackerService + GRDB track store.
//

import AidokuDomain
import AidokuTracking
import Foundation

/// Production `TrackerServing` wrapping the real tracker engine.
public actor LiveTrackerService: TrackerServing {
    private let trackerService: AidokuTracking.TrackerService
    private let trackStore: any TrackStore
    private let eventBus: AppEventBus

    public init(
        trackerService: AidokuTracking.TrackerService,
        trackStore: any TrackStore,
        eventBus: AppEventBus
    ) {
        self.trackerService = trackerService
        self.trackStore = trackStore
        self.eventBus = eventBus
    }

    public func links(for manga: MangaID) async throws -> [TrackerLink] {
        let items = await trackStore.tracks(sourceKey: manga.sourceKey, mangaKey: manga.mangaKey)
        return items.map { item in
            TrackerLink(
                trackerID: item.trackerId,
                remoteID: item.id,
                title: item.title,
                chapterOffset: item.chapterOffset
            )
        }
    }

    public func link(manga: MangaID, to link: TrackerLink) async throws {
        let item = TrackItem(
            id: link.remoteID,
            trackerId: link.trackerID,
            sourceId: manga.sourceKey,
            mangaId: manga.mangaKey,
            title: link.title,
            chapterOffset: link.chapterOffset
        )
        do {
            try await trackStore.saveTrack(item)
            await eventBus.publish(.tracker(.linked(manga)))
        } catch {
            throw AidokuError.persistence(String(describing: error))
        }
    }

    public func unlink(manga: MangaID, trackerID: String) async throws {
        let items = await trackStore.tracks(sourceKey: manga.sourceKey, mangaKey: manga.mangaKey)
        for item in items where item.trackerId == trackerID {
            do {
                try await trackStore.removeTrack(item)
            } catch {
                throw AidokuError.persistence(String(describing: error))
            }
        }
        await eventBus.publish(.tracker(.updated(manga)))
    }

    public func setChapterProgress(manga: MangaID, chapter: Float?, volume: Int?) async throws {
        let chapterKey: String
        if let chapter {
            chapterKey = String(chapter)
        } else if let volume {
            chapterKey = "v\(volume)"
        } else {
            chapterKey = "progress"
        }
        let completed = CompletedChapter(
            sourceKey: manga.sourceKey,
            mangaKey: manga.mangaKey,
            chapterKey: chapterKey,
            chapterNumber: chapter,
            volumeNumber: volume.map { Float($0) }
        )
        await trackerService.setCompleted(chapter: completed)
        await eventBus.publish(.tracker(.updated(manga)))
    }

    public func isLoggedIn(trackerID: String) async -> Bool {
        guard let tracker = await trackerService.getTracker(id: trackerID) else {
            return false
        }
        return await tracker.isLoggedIn
    }
}
