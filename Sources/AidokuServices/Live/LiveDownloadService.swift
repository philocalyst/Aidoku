//
//  LiveDownloadService.swift
//  AidokuServices
//
//  Facade over AidokuDownloads.DownloadService.
//

import AidokuDomain
import AidokuDownloads
import Foundation

/// Production `DownloadServing` wrapping the real download queue.
public actor LiveDownloadService: DownloadServing {
    private let downloadService: AidokuDownloads.DownloadService
    private let lookup: MetadataLookup
    private let eventBus: AppEventBus
    private var eventTask: Task<Void, Never>?

    /// Lightweight manga/chapter metadata lookup used when enqueueing downloads.
    public struct MetadataLookup: Sendable {
        public var mangaTitle: @Sendable (MangaID) async -> String?
        public var mangaCover: @Sendable (MangaID) async -> String?
        public var chapter: @Sendable (ChapterID) async -> ChapterDTO?

        public init(
            mangaTitle: @escaping @Sendable (MangaID) async -> String? = { _ in nil },
            mangaCover: @escaping @Sendable (MangaID) async -> String? = { _ in nil },
            chapter: @escaping @Sendable (ChapterID) async -> ChapterDTO? = { _ in nil }
        ) {
            self.mangaTitle = mangaTitle
            self.mangaCover = mangaCover
            self.chapter = chapter
        }
    }

    public init(
        downloadService: AidokuDownloads.DownloadService,
        lookup: MetadataLookup = .init(),
        eventBus: AppEventBus
    ) {
        self.downloadService = downloadService
        self.lookup = lookup
        self.eventBus = eventBus
    }

    /// Start forwarding download engine events onto the shared `AppEventBus`.
    public func startEventForwarding() {
        guard eventTask == nil else { return }
        eventTask = Task { [downloadService, eventBus] in
            let stream = await downloadService.events()
            for await event in stream {
                // Stream yields Domain.DownloadEvent (shared by AidokuDownloads).
                await eventBus.publish(.download(event))
            }
        }
    }

    public func queue(chapters: [ChapterID]) async throws {
        var byManga: [MangaID: [ChapterID]] = [:]
        for chapter in chapters {
            byManga[chapter.mangaID, default: []].append(chapter)
        }

        for (mangaID, chapterIDs) in byManga {
            let title = await lookup.mangaTitle(mangaID) ?? mangaID.mangaKey
            let cover = await lookup.mangaCover(mangaID)
            let manga = AidokuDownloads.DownloadManga(
                sourceKey: mangaID.sourceKey,
                key: mangaID.mangaKey,
                title: title,
                cover: cover
            )
            var downloadChapters: [AidokuDownloads.DownloadChapter] = []
            for id in chapterIDs {
                if let dto = await lookup.chapter(id) {
                    downloadChapters.append(AidokuDownloads.DownloadChapter(dto: dto))
                } else {
                    downloadChapters.append(AidokuDownloads.DownloadChapter(key: id.chapterKey, title: id.chapterKey))
                }
            }
            _ = await downloadService.download(manga: manga, chapters: downloadChapters)
            for id in chapterIDs {
                await eventBus.publish(.download(.queued(id)))
            }
        }
    }

    public func cancel(chapters: [ChapterID]) async throws {
        let ids = chapters.map { AidokuDownloads.DownloadChapterIdentifier($0) }
        await downloadService.cancelDownloads(for: ids)
        for chapter in chapters {
            await eventBus.publish(.download(.cancelled(chapter)))
        }
    }

    public func pause() async throws {
        await downloadService.pauseDownloads()
        await eventBus.publish(.download(.paused))
    }

    public func resume() async throws {
        await downloadService.resumeDownloads()
        await eventBus.publish(.download(.resumed))
    }

    public func state(for chapter: ChapterID) async throws -> DownloadState {
        let identifier = AidokuDownloads.DownloadChapterIdentifier(chapter)
        if await downloadService.isChapterDownloaded(chapter: identifier) {
            return .finished
        }
        let queue = await downloadService.getDownloadQueue()
        for downloads in queue.values {
            if let item = downloads.first(where: { $0.chapterIdentifier == identifier }) {
                return mapStatus(item.status, progress: item.progress, total: item.total)
            }
        }
        // `getDownloadStatus` is nonisolated on DownloadService.
        let diskStatus: AidokuDownloads.DownloadStatus = downloadService.getDownloadStatus(for: identifier)
        return mapStatus(diskStatus, progress: 0, total: 0)
    }

    public func downloads() async throws -> [DownloadDescriptor] {
        let queue = await downloadService.getDownloadQueue()
        var result: [DownloadDescriptor] = []
        for downloads in queue.values {
            for item in downloads {
                result.append(
                    DownloadDescriptor(
                        chapterID: item.chapterIdentifier.chapterID,
                        state: mapStatus(item.status, progress: item.progress, total: item.total)
                    )
                )
            }
        }
        return result
    }

    public func removeDownload(for chapter: ChapterID) async throws {
        await downloadService.delete(chapters: [AidokuDownloads.DownloadChapterIdentifier(chapter)])
    }

    private func mapStatus(
        _ status: AidokuDownloads.DownloadStatus,
        progress: Int,
        total: Int
    ) -> DownloadState {
        switch status {
        case .none: .none
        case .queued: .queued
        case .downloading: .downloading(completed: progress, total: total)
        case .paused: .paused
        case .cancelled: .cancelled
        case .finished: .finished
        case .failed: .failed(message: "Download failed")
        }
    }
}
