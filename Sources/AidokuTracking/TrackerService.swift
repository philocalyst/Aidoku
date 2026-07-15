//
//  TrackerService.swift
//  AidokuTracking
//
//  Actor-backed replacement for TrackerManager.
//

import AidokuDomain
import Foundation

/// Central interface for interacting with title tracking services.
public actor TrackerService {
    private let trackStore: any TrackStore
    private let history: any HistoryProvider
    private let settings: any TrackingSettings
    private let eventBus: AppEventBus?
    private let logger: any TrackingLogger

    private var trackers: [any Tracker]
    private var isProcessingPageUpdates = false
    private var trackingState: PageTrackingState

    /// - Parameter pageTrackingState: Initial page-queue state. Prefer preloading via
    ///   `TrackStore.loadPageTrackingState()` so construction stays synchronous (no pool blocking).
    public init(
        trackers: [any Tracker],
        trackStore: any TrackStore,
        history: any HistoryProvider = EmptyHistoryProvider(),
        settings: any TrackingSettings = DefaultTrackingSettings(),
        eventBus: AppEventBus? = nil,
        logger: any TrackingLogger = NoOpTrackingLogger(),
        pageTrackingState: PageTrackingState = PageTrackingState()
    ) {
        self.trackers = trackers
        self.trackStore = trackStore
        self.history = history
        self.settings = settings
        self.eventBus = eventBus
        self.logger = logger
        self.trackingState = pageTrackingState
    }

    /// Load persisted page-tracking queue (call once after bootstrap).
    public func loadPageTrackingState() async {
        trackingState = await trackStore.loadPageTrackingState()
    }

    // MARK: - Registry

    public func allTrackers() -> [any Tracker] { trackers }

    public func getTracker(id: String) -> (any Tracker)? {
        trackers.first { $0.id == id }
    }

    public func hasAvailableTrackers() async -> Bool {
        for tracker in trackers where !(tracker is any EnhancedTracker) {
            if await tracker.isLoggedIn {
                return true
            }
        }
        return false
    }

    public func hasAvailableTrackers(sourceKey: String, mangaKey: String) async -> Bool {
        for tracker in trackers {
            if await tracker.canRegister(sourceKey: sourceKey, mangaKey: mangaKey) {
                return true
            }
        }
        return false
    }

    // MARK: - Chapter completion

    /// Send chapter-read update to logged-in (non-page) trackers.
    public func setCompleted(chapter: CompletedChapter, skipTrackerId: String? = nil) async {
        let chapterNum = chapter.chapterNumber
        let volumeNum = chapter.volumeNumber.flatMap { Int(floor($0)) }
        guard chapterNum != nil || volumeNum != nil else { return }

        let displayMode = await settings.chapterDisplayMode(
            sourceKey: chapter.sourceKey,
            mangaKey: chapter.mangaKey
        )
        let trackItems = await trackStore.tracks(
            sourceKey: chapter.sourceKey,
            mangaKey: chapter.mangaKey
        )

        for item in trackItems {
            guard
                skipTrackerId != item.trackerId,
                let tracker = getTracker(id: item.trackerId),
                !(tracker is any PageTracker),
                let state = try? await tracker.getState(trackId: item.id)
            else { continue }

            var shouldUpdate = false
            if displayMode == .chapterNumber {
                let hasChapterProgress = chapterNum != nil && (state.lastReadChapter ?? 0) < chapterNum!
                let hasVolumeProgress = volumeNum != nil && (state.lastReadChapter ?? 0) < Float(volumeNum!)
                shouldUpdate = hasChapterProgress || hasVolumeProgress
            } else if displayMode == .volumeNumber {
                let hasChapterProgress = chapterNum != nil && (state.lastReadVolume ?? 0) < Int(floor(chapterNum!))
                let hasVolumeProgress = volumeNum != nil && (state.lastReadVolume ?? 0) < volumeNum!
                shouldUpdate = hasChapterProgress || hasVolumeProgress
            } else {
                let hasChapterProgress = chapterNum != nil && (state.lastReadChapter ?? 0) < chapterNum!
                let hasVolumeProgress = volumeNum != nil && (state.lastReadVolume ?? 0) < volumeNum!
                shouldUpdate = hasChapterProgress || hasVolumeProgress
            }
            guard shouldUpdate else { continue }

            var update = TrackUpdate()

            if displayMode == .chapterNumber {
                if let chapterNum, chapterNum > 0 {
                    let newChapterNumber = Self.applyChapterOffset(
                        to: chapterNum,
                        offset: item.chapterOffset,
                        maxChapters: state.totalChapters
                    )
                    if state.lastReadChapter ?? 0 < newChapterNumber {
                        update.lastReadChapter = newChapterNumber
                    }
                } else if let volumeNum {
                    let chapterFromVolume = Self.applyChapterOffset(
                        to: Float(volumeNum),
                        offset: item.chapterOffset,
                        maxChapters: state.totalChapters
                    )
                    if chapterFromVolume > state.lastReadChapter ?? 0 {
                        update.lastReadChapter = chapterFromVolume
                    }
                }
            } else if displayMode == .volumeNumber {
                if let volumeNum, volumeNum > 0 && state.lastReadVolume ?? 0 < volumeNum {
                    update.lastReadVolume = volumeNum
                } else if let chapterNum {
                    let volumeFromChapter = Int(floor(chapterNum))
                    if volumeFromChapter > state.lastReadVolume ?? 0 {
                        update.lastReadVolume = volumeFromChapter
                    }
                }
            } else {
                if let chapterNum, chapterNum > 0 {
                    let newChapterNumber = Self.applyChapterOffset(
                        to: chapterNum,
                        offset: item.chapterOffset,
                        maxChapters: state.totalChapters
                    )
                    if state.lastReadChapter ?? 0 < newChapterNumber {
                        update.lastReadChapter = newChapterNumber
                    }
                }
                if let volumeNum, volumeNum > 0 && state.lastReadVolume ?? 0 < volumeNum {
                    update.lastReadVolume = volumeNum
                }
            }

            let readLastChapter: Bool
            if chapterNum != nil, let totalChapters = state.totalChapters, let lastReadChapter = state.lastReadChapter {
                readLastChapter = totalChapters == Int(floor(lastReadChapter))
            } else if (chapterNum == nil || displayMode == .volumeNumber) && update.lastReadVolume != nil {
                readLastChapter = update.lastReadVolume == state.totalVolumes
            } else {
                readLastChapter = false
            }

            if readLastChapter {
                if state.finishReadDate == nil {
                    update.finishReadDate = Date()
                }
                update.status = .completed
            } else if state.status.map({ $0 != .reading && $0 != .rereading }) ?? true {
                let isPlanning = state.status.map { $0 == .planning } ?? false
                if state.startReadDate == nil && (state.status == nil || isPlanning) {
                    update.startReadDate = Date()
                }
                let isCompleted = state.status.map { $0 == .completed } ?? false
                update.status = isCompleted ? .rereading : .reading
            }

            do {
                try await tracker.update(trackId: item.id, update: update)
            } catch {
                await logger.error("Failed to set tracker chapter as completed (\(tracker.id)): \(error)")
            }
        }
    }

    // MARK: - Page progress

    public func setProgress(
        sourceKey: String,
        mangaKey: String,
        chapter: ChapterDTO,
        progress: ChapterReadProgress
    ) async {
        await setProgress(sourceKey: sourceKey, mangaKey: mangaKey, chapters: [chapter], progress: progress)
    }

    public func setProgress(
        sourceKey: String,
        mangaKey: String,
        chapters: [ChapterDTO],
        progress: ChapterReadProgress
    ) async {
        let trackItems = await trackStore.tracks(sourceKey: sourceKey, mangaKey: mangaKey)
        var newUpdates: [PageTrackUpdate] = []

        for item in trackItems {
            guard getTracker(id: item.trackerId) is any PageTracker else { continue }
            for chapter in chapters {
                newUpdates.append(.init(
                    trackerId: item.trackerId,
                    trackId: item.id,
                    chapter: chapter,
                    progress: progress
                ))
            }
        }

        await queuePageUpdates(newUpdates)
        await processPendingUpdates()
    }

    // MARK: - Register / remove

    public func register(
        tracker: any Tracker,
        manga: TrackableManga,
        item: TrackSearchItem
    ) async {
        let highestReadNumber = await history.highestReadNumber(
            sourceKey: manga.sourceKey,
            mangaKey: manga.mangaKey
        )
        let earliestReadDate = await history.earliestReadDate(
            sourceKey: manga.sourceKey,
            mangaKey: manga.mangaKey
        )

        do {
            let id = try await tracker.register(
                trackId: item.id,
                highestChapterRead: highestReadNumber,
                earliestReadDate: earliestReadDate
            )
            let trackItem = TrackItem(
                id: id ?? item.id,
                trackerId: tracker.id,
                sourceId: manga.sourceKey,
                mangaId: manga.mangaKey,
                title: item.title ?? manga.title,
                chapterOffset: 0
            )
            await saveTrackItem(item: trackItem)

            let autoSync = await settings.autoSyncFromTracker()
            if autoSync || tracker is any EnhancedTracker || tracker is any PageTracker {
                await syncProgressFromTracker(tracker: tracker, trackItem: trackItem, manga: manga)
            }
        } catch {
            await logger.error("Failed to register tracker \(tracker.id): \(error)")
        }
    }

    public func saveTrackItem(item: TrackItem) async {
        do {
            try await trackStore.saveTrack(item)
            await eventBus?.publish(.tracker(.linked(
                MangaID(sourceKey: item.sourceId, mangaKey: item.mangaId)
            )))
        } catch {
            await logger.error("TrackService.saveTrackItem: \(error)")
        }
    }

    public func removeTrackItem(item: TrackItem) async {
        do {
            try await trackStore.removeTrack(item)
            await eventBus?.publish(.tracker(.updated(
                MangaID(sourceKey: item.sourceId, mangaKey: item.mangaId)
            )))
        } catch {
            await logger.error("TrackService.removeTrackItem: \(error)")
        }
    }

    public func setTrackChapterOffset(item: TrackItem, chapterOffset: Int) async {
        do {
            try await trackStore.setChapterOffset(
                trackerId: item.trackerId,
                sourceKey: item.sourceId,
                mangaKey: item.mangaId,
                chapterOffset: chapterOffset
            )
            await eventBus?.publish(.tracker(.updated(
                MangaID(sourceKey: item.sourceId, mangaKey: item.mangaId)
            )))
        } catch {
            await logger.error("TrackService.setTrackChapterOffset: \(error)")
        }
    }

    public func isTracking(sourceKey: String, mangaKey: String) async -> Bool {
        await trackStore.hasTrack(sourceKey: sourceKey, mangaKey: mangaKey)
    }

    // MARK: - Sync from tracker

    public func syncProgressFromTracker(
        tracker: any Tracker,
        trackItem: TrackItem,
        manga: TrackableManga,
        chapters: [ChapterDTO]? = nil
    ) async {
        if tracker is any PageTracker {
            await syncPageTrackerHistory(tracker: tracker, manga: manga, chapters: chapters)
        } else {
            let chaptersToMark = await getChaptersToSyncProgressFromTracker(
                tracker: tracker,
                trackItem: trackItem,
                manga: manga,
                chapters: chapters
            )
            if !chaptersToMark.isEmpty {
                await history.addHistory(
                    sourceKey: manga.sourceKey,
                    mangaKey: manga.mangaKey,
                    chapters: chaptersToMark,
                    skipTrackerId: tracker.id
                )
            }
        }
    }

    public func syncPageTrackerHistory(
        tracker: (any Tracker)? = nil,
        manga: TrackableManga,
        chapters: [ChapterDTO]? = nil
    ) async {
        let chapters = if let chapters {
            chapters
        } else {
            await history.chapters(sourceKey: manga.sourceKey, mangaKey: manga.mangaKey)
        }
        guard !chapters.isEmpty else { return }

        var result: [String: ChapterReadProgress] = [:]
        let trackItems = await trackStore.tracks(sourceKey: manga.sourceKey, mangaKey: manga.mangaKey)

        for item in trackItems {
            guard let targetTracker = getTracker(id: item.trackerId) as? any PageTracker else { continue }
            if let tracker, targetTracker.id != tracker.id { continue }
            do {
                let batchProgress = try await targetTracker.getProgress(trackId: item.id, chapters: chapters)
                if result.isEmpty {
                    result = batchProgress
                } else {
                    for (chapterKey, progress) in batchProgress {
                        if let existing = result[chapterKey] {
                            if let existingDate = existing.date, let newDate = progress.date, newDate > existingDate {
                                result[chapterKey] = progress
                            }
                        } else {
                            result[chapterKey] = progress
                        }
                    }
                }
            } catch {
                await logger.error("Failed to get tracker progress (\(targetTracker.id)): \(error)")
            }
        }

        guard !result.isEmpty else { return }

        let applyResult = await history.applyPageProgress(
            sourceKey: manga.sourceKey,
            mangaKey: manga.mangaKey,
            progress: result
        )
        if !applyResult.completedChapterKeys.isEmpty || !applyResult.progressedPages.isEmpty {
            await eventBus?.publish(.historyChanged(
                MangaID(sourceKey: manga.sourceKey, mangaKey: manga.mangaKey)
            ))
        }
    }

    public func bindEnhancedTrackers(manga: TrackableManga) async {
        for tracker in trackers where tracker is any EnhancedTracker {
            if await tracker.canRegister(sourceKey: manga.sourceKey, mangaKey: manga.mangaKey) {
                do {
                    let items = try await tracker.search(for: manga, includeNsfw: true)
                    guard let item = items.first else {
                        await logger.error("Unable to find track item from tracker \(tracker.id)")
                        return
                    }
                    await register(tracker: tracker, manga: manga, item: item)
                } catch {
                    await logger.error("Unable to find track item from tracker \(tracker.id): \(error)")
                }
            }
        }
    }

    // MARK: - Chapter offset math

    public nonisolated static func applyChapterOffset(
        to chapter: Float,
        offset: Int,
        maxChapters: Int?
    ) -> Float {
        var adjusted = chapter + Float(offset)
        adjusted = max(0, adjusted)
        if let maxChapters {
            adjusted = min(adjusted, Float(maxChapters))
        }
        return adjusted
    }

    public func getChaptersToSyncProgressFromTracker(
        tracker: any Tracker,
        trackItem: TrackItem,
        manga: TrackableManga,
        chapters: [ChapterDTO]? = nil,
        currentHighestRead: Float? = nil
    ) async -> [ChapterDTO] {
        guard
            let state = try? await tracker.getState(trackId: trackItem.id),
            (state.lastReadChapter ?? 0) > 0 || (state.lastReadVolume ?? 0) > 0
        else {
            return []
        }

        let trackerChapter = state.lastReadChapter
        let trackerVolume = state.lastReadVolume

        let chapters = if let chapters {
            chapters
        } else {
            await history.chapters(sourceKey: manga.sourceKey, mangaKey: manga.mangaKey)
        }
        guard !chapters.isEmpty else { return [] }

        let resolvedHighestRead: Float
        if let currentHighestRead {
            resolvedHighestRead = currentHighestRead
        } else {
            let highest = await history.highestReadNumber(
                sourceKey: manga.sourceKey,
                mangaKey: manga.mangaKey
            )
            resolvedHighestRead = highest ?? 0
        }

        let displayMode = await settings.chapterDisplayMode(
            sourceKey: manga.sourceKey,
            mangaKey: manga.mangaKey
        )

        var chaptersToMark: [ChapterDTO] = []

        if displayMode == .chapterNumber {
            if let trackerChapter {
                let offsetTrackerLastReadChapter = Self.applyChapterOffset(
                    to: trackerChapter,
                    offset: -trackItem.chapterOffset,
                    maxChapters: state.totalChapters
                )
                if offsetTrackerLastReadChapter > resolvedHighestRead {
                    chaptersToMark = chapters.filter {
                        ($0.chapterNumber ?? $0.volumeNumber ?? 0) <= offsetTrackerLastReadChapter
                    }
                }
            }
        } else if displayMode == .volumeNumber {
            if let trackerVolume, trackerVolume > 0 && Float(trackerVolume) > resolvedHighestRead {
                chaptersToMark = chapters.filter {
                    ($0.volumeNumber ?? $0.chapterNumber ?? 0) <= Float(trackerVolume)
                }
            }
        } else {
            var checkedForChapters = false
            if let trackerChapter {
                let offsetTrackerLastReadChapter = Self.applyChapterOffset(
                    to: trackerChapter,
                    offset: -trackItem.chapterOffset,
                    maxChapters: state.totalChapters
                )
                if offsetTrackerLastReadChapter > resolvedHighestRead {
                    chaptersToMark = chapters.filter {
                        if let chapter = $0.chapterNumber, floor(chapter) <= offsetTrackerLastReadChapter {
                            true
                        } else {
                            false
                        }
                    }
                    checkedForChapters = true
                }
            }
            let foundNoChapters = checkedForChapters && chaptersToMark.isEmpty
            if let trackerVolume, trackerVolume > 0 && (foundNoChapters || trackerChapter == nil) {
                chaptersToMark = chapters.filter {
                    if let volume = $0.volumeNumber, volume <= Float(trackerVolume) {
                        true
                    } else {
                        false
                    }
                }
            }
        }

        return chaptersToMark
    }

    // MARK: - Page tracking queue

    public func processPendingUpdates() async {
        guard !trackingState.pendingPageUpdates.isEmpty else { return }
        // Actor reentrancy: skip if a prior call is mid-flight after an await.
        guard !isProcessingPageUpdates else { return }
        isProcessingPageUpdates = true
        defer { isProcessingPageUpdates = false }

        var stillPending: [PageTrackUpdate] = []
        var successes = 0

        for var update in trackingState.pendingPageUpdates {
            guard let tracker = getTracker(id: update.trackerId) as? any PageTracker else {
                continue
            }
            do {
                let chapter = ChapterDTO(
                    id: ChapterID(sourceKey: "", mangaKey: "", chapterKey: update.chapterKey),
                    chapterNumber: update.chapterNumber,
                    volumeNumber: update.volumeNumber
                )
                try await tracker.setProgress(
                    trackId: update.trackId,
                    chapter: chapter,
                    progress: update.progress
                )
                if update.failCount > 0 {
                    successes += 1
                }
            } catch {
                await logger.error("Failed to set tracker progress (\(tracker.id)): \(error)")
                update.failCount += 1
                if update.failCount >= 3 {
                    await logger.warn("Removing failed page update after 3 attempts: \(update.chapterKey)")
                    continue
                }
                stillPending.append(update)
            }
        }

        if successes > 0 {
            await logger.info(
                "Processed \(successes) previously failed page tracker update\(successes > 1 ? "s" : "")"
            )
        }

        trackingState.pendingPageUpdates = stillPending
        await trackStore.savePageTrackingState(trackingState)
    }

    private func queuePageUpdates(_ updates: [PageTrackUpdate]) async {
        for update in updates {
            let existingIndex = trackingState.pendingPageUpdates.firstIndex(where: {
                $0.trackerId == update.trackerId
                    && $0.trackId == update.trackId
                    && $0.chapterKey == update.chapterKey
            })
            if let existingIndex {
                trackingState.pendingPageUpdates.remove(at: existingIndex)
            }
            trackingState.pendingPageUpdates.append(update)
        }
        await trackStore.savePageTrackingState(trackingState)
    }

    /// Test helper: inspect pending page-track queue.
    public func pendingPageUpdateCount() -> Int {
        trackingState.pendingPageUpdates.count
    }
}

// MARK: - Settings

public protocol TrackingSettings: Sendable {
    func chapterDisplayMode(sourceKey: String, mangaKey: String) async -> ChapterTitleDisplayMode
    func autoSyncFromTracker() async -> Bool
}

public struct DefaultTrackingSettings: TrackingSettings {
    private let store: (any KeyValueStore)?

    public init(store: (any KeyValueStore)? = nil) {
        self.store = store
    }

    public func chapterDisplayMode(sourceKey: String, mangaKey: String) async -> ChapterTitleDisplayMode {
        guard let store else { return .default }
        let key = "Manga.chapterDisplayMode.\(sourceKey).\(mangaKey)"
        let raw = await store.integer(forKey: key)
        return ChapterTitleDisplayMode(rawValue: raw) ?? .default
    }

    public func autoSyncFromTracker() async -> Bool {
        guard let store else { return false }
        return await store.bool(forKey: "Tracking.autoSyncFromTracker")
    }
}
