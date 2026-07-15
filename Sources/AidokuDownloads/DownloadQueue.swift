//
//  DownloadQueue.swift
//  AidokuDownloads
//
//  Stores queued and active downloads.
//  Creates a DownloadTask for every source; only one chapter per source at a time.
//  Idle waiting uses AsyncStream / continuations — NO busy-wait loops.
//

import AidokuDomain
import Foundation

/// Queue of chapter downloads, one active `DownloadTask` per source.
public actor DownloadQueue {
    private let cache: DownloadCache
    private let pageProvider: any PageProvider
    private let httpClient: any HTTPClient
    private let archiveWriter: any ArchiveWriter
    private let queueStateStore: any QueueStateStore
    private let eventHub: DownloadEventHub
    private let backgroundScheduler: any BackgroundScheduler
    private var configuration: DownloadConfiguration

    /// All queued downloads keyed by source id.
    private(set) var queue: [String: [Download]] = [:]
    private var tasks: [String: DownloadTask] = [:]
    private var progressBlocks: [DownloadChapterIdentifier: @Sendable (Int, Int) -> Void] = [:]

    private var paused = false
    private var sendCancelNotification = true

    /// Continuations waiting for the queue to become fully idle (empty).
    private var idleWaiters: [CheckedContinuation<Void, Never>] = []
    /// Continuations waiting for any state change (used by optional idle stream).
    private var stateContinuations: [UUID: AsyncStream<Void>.Continuation] = [:]

    private var onCompletion: (@Sendable () -> Void)?

    public static let backgroundTaskIdentifierSuffix = ".download"

    public init(
        cache: DownloadCache,
        pageProvider: any PageProvider,
        httpClient: any HTTPClient = URLSessionHTTPClient(),
        archiveWriter: any ArchiveWriter = NoOpArchiveWriter(),
        queueStateStore: any QueueStateStore = InMemoryQueueStateStore(),
        eventHub: DownloadEventHub = DownloadEventHub(),
        backgroundScheduler: any BackgroundScheduler = NoOpBackgroundScheduler(),
        configuration: DownloadConfiguration = .default,
        onCompletion: (@Sendable () -> Void)? = nil
    ) {
        self.cache = cache
        self.pageProvider = pageProvider
        self.httpClient = httpClient
        self.archiveWriter = archiveWriter
        self.queueStateStore = queueStateStore
        self.eventHub = eventHub
        self.backgroundScheduler = backgroundScheduler
        self.configuration = configuration
        self.onCompletion = onCompletion
    }

    public func setOnCompletion(_ onCompletion: (@Sendable () -> Void)?) {
        self.onCompletion = onCompletion
    }

    public func updateConfiguration(_ configuration: DownloadConfiguration) {
        self.configuration = configuration
        for task in Array(tasks.values) {
            Task { await task.updateConfiguration(configuration) }
        }
    }

    // MARK: - Idle waiting (AsyncStream / continuation — no busy-wait)

    /// Suspends until the queue is empty. Returns immediately if already idle.
    /// Check + registration is atomic on the actor (no busy-wait, no lost wakeups).
    public func waitUntilIdle() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            if queue.isEmpty {
                continuation.resume()
            } else {
                idleWaiters.append(continuation)
            }
        }
    }

    /// Stream that yields whenever queue membership changes. Completes never; cancel to stop.
    public func stateChanges() -> AsyncStream<Void> {
        let id = UUID()
        return AsyncStream { continuation in
            stateContinuations[id] = continuation
            continuation.onTermination = { [weak self] _ in
                Task { await self?.removeStateContinuation(id) }
            }
        }
    }

    private func removeStateContinuation(_ id: UUID) {
        stateContinuations[id] = nil
    }

    private func notifyStateChanged() {
        for continuation in Array(stateContinuations.values) {
            continuation.yield(())
        }
        if queue.isEmpty {
            let waiters = idleWaiters
            idleWaiters.removeAll()
            for waiter in waiters {
                waiter.resume()
            }
        }
    }

    // MARK: - Control

    public func start() async {
        paused = false
        guard !queue.isEmpty else {
            notifyStateChanged()
            return
        }

        // Optional background scheduling hook (no BGTaskScheduler).
        try? await backgroundScheduler.schedule(
            id: "downloads",
            earliestBeginDate: nil
        )

        await initAndResumeTasks()
    }

    private func initAndResumeTasks() async {
        // Snapshot so await-ing per task cannot race with queue mutations.
        for (sourceKey, downloads) in Array(queue) {
            if tasks[sourceKey] == nil {
                let task = DownloadTask(
                    id: sourceKey,
                    cache: cache,
                    downloads: downloads,
                    pageProvider: pageProvider,
                    httpClient: httpClient,
                    archiveWriter: archiveWriter,
                    configuration: configuration
                )
                await task.setDelegate(self)
                tasks[sourceKey] = task
            }
            await tasks[sourceKey]?.resume()
        }
    }

    public func resume() async {
        paused = false
        await eventHub.publish(.resumed)
        let snapshot = Array(tasks.values)
        await withTaskGroup(of: Void.self) { group in
            for task in snapshot {
                group.addTask { await task.resume() }
            }
        }
    }

    public func pause() async {
        paused = true
        await eventHub.publish(.paused)
        let snapshot = Array(tasks.values)
        await withTaskGroup(of: Void.self) { group in
            for task in snapshot {
                group.addTask { await task.pause() }
            }
        }
    }

    @discardableResult
    public func add(
        chapters: [DownloadChapter],
        manga: DownloadManga,
        autoStart: Bool = true
    ) async -> [Download] {
        var downloads: [Download] = []
        for chapter in chapters {
            let identifier = DownloadChapterIdentifier(
                sourceKey: manga.sourceKey,
                mangaKey: manga.key,
                chapterKey: chapter.key
            )
            if await cache.isChapterDownloaded(identifier: identifier) {
                continue
            }
            // Create tmp directory so we know it's queued.
            cache.tmpDirectory(for: identifier).downloads_createDirectory()
            let download = Download.from(manga: manga, chapter: chapter)
            downloads.append(download)
            if queue[manga.sourceKey] == nil {
                queue[manga.sourceKey] = [download]
            } else {
                queue[manga.sourceKey]?.append(download)
                await tasks[manga.sourceKey]?.add(download: download)
            }
            await eventHub.publish(.queued(identifier.chapterID))
        }
        if autoStart {
            await start()
        }
        await saveQueueState()
        notifyStateChanged()
        return downloads
    }

    public func cancelDownload(for chapter: DownloadChapterIdentifier) async {
        if let task = tasks[chapter.sourceKey] {
            await task.cancel(chapter: chapter)
        } else {
            cache.tmpDirectory(for: chapter).downloads_removeItem()
        }
        await saveQueueState()
        notifyStateChanged()
    }

    public func cancelDownloads(for chapters: [DownloadChapterIdentifier]) async {
        sendCancelNotification = false
        defer { sendCancelNotification = true }
        for chapter in chapters {
            if let task = tasks[chapter.sourceKey] {
                await task.cancel(chapter: chapter)
            } else {
                cache.tmpDirectory(for: chapter).downloads_removeItem()
            }
            if let queueItem = queue[chapter.sourceKey]?.firstIndex(where: {
                $0.chapterIdentifier == chapter
            }) {
                queue[chapter.sourceKey]?.remove(at: queueItem)
            }
            await eventHub.publish(.cancelled(chapter.chapterID))
        }
        await saveQueueState()
        notifyStateChanged()
    }

    public func cancelDownloads(for manga: DownloadMangaIdentifier) async {
        if let task = tasks[manga.sourceKey] {
            await task.cancel(manga: manga)
        } else {
            cache.directory(for: manga)
                .downloads_contents
                .filter { $0.lastPathComponent.hasPrefix(".tmp") }
                .forEach { $0.downloads_removeItem() }
        }
        await saveQueueState()
        notifyStateChanged()
    }

    public func cancelAll() async {
        sendCancelNotification = false
        defer { sendCancelNotification = true }
        for task in Array(tasks.values) {
            await task.cancel()
        }
        let cancelledIDs = queue.values.flatMap { $0.map(\.chapterIdentifier.chapterID) }
        queue = [:]
        for id in cancelledIDs {
            await eventHub.publish(.cancelled(id))
        }
        await saveQueueState()
        notifyStateChanged()
    }

    public func onProgress(
        for chapter: DownloadChapterIdentifier,
        block: @escaping @Sendable (Int, Int) -> Void
    ) {
        progressBlocks[chapter] = block
    }

    public func removeProgressBlock(for chapter: DownloadChapterIdentifier) {
        progressBlocks.removeValue(forKey: chapter)
    }

    // MARK: - Persistence

    public func saveQueueState() async {
        guard let data = try? JSONEncoder().encode(queue) else { return }
        try? await queueStateStore.save(data)
    }

    public func loadQueueState() async {
        guard
            let data = try? await queueStateStore.load(),
            let queueState = try? JSONDecoder().decode([String: [Download]].self, from: data)
        else {
            return
        }
        queue = queueState
        if !queue.isEmpty {
            await start()
        }
        notifyStateChanged()
    }

    public func hasQueuedDownloads() -> Bool {
        !queue.isEmpty
    }

    public func isRunning() async -> Bool {
        // Copy first: `where await` over Dictionary.Values hits the async
        // makeIterator path on some toolchains.
        for task in Array(tasks.values) {
            if await task.running {
                return true
            }
        }
        return false
    }

    public func isPaused() -> Bool {
        paused
    }

    public func currentQueue() -> [String: [Download]] {
        queue
    }
}

// MARK: - Task Delegate

extension DownloadQueue: DownloadTaskDelegate {
    func taskCancelled(task: DownloadTask) async {
        await taskFinished(task: task)
    }

    func taskPaused(task _: DownloadTask) async {}

    func taskFinished(task: DownloadTask) async {
        tasks.removeValue(forKey: task.id)
        queue.removeValue(forKey: task.id)
        await saveQueueState()
        notifyStateChanged()
    }

    func downloadFinished(download: Download) async {
        await removeFromQueue(download: download)
        progressBlocks.removeValue(forKey: download.chapterIdentifier)
        onCompletion?()
        await eventHub.publish(.finished(download.chapterIdentifier.chapterID))
        notifyStateChanged()
    }

    func downloadCancelled(download: Download) async {
        await removeFromQueue(download: download)
        progressBlocks.removeValue(forKey: download.chapterIdentifier)
        if sendCancelNotification {
            await eventHub.publish(.cancelled(download.chapterIdentifier.chapterID))
        }
        notifyStateChanged()
    }

    func downloadFailed(download: Download, message: String) async {
        await removeFromQueue(download: download)
        progressBlocks.removeValue(forKey: download.chapterIdentifier)
        await eventHub.publish(.failed(download.chapterIdentifier.chapterID, message: message))
        notifyStateChanged()
    }

    func downloadProgressChanged(download: Download) async {
        if let index = queue[download.chapterIdentifier.sourceKey]?.firstIndex(where: { $0 == download }) {
            queue[download.chapterIdentifier.sourceKey]?[index] = download
        }
        if let block = progressBlocks[download.chapterIdentifier] {
            block(download.progress, download.total)
        }
        await eventHub.publish(
            .progressed(
                download.chapterIdentifier.chapterID,
                completed: download.progress,
                total: download.total
            )
        )
    }

    private func removeFromQueue(download: Download) async {
        var sourceDownloads = queue[download.chapterIdentifier.sourceKey] ?? []
        sourceDownloads.removeAll { $0 == download }
        if sourceDownloads.isEmpty {
            queue.removeValue(forKey: download.chapterIdentifier.sourceKey)
        } else {
            queue[download.chapterIdentifier.sourceKey] = sourceDownloads
        }
        await saveQueueState()
    }
}
