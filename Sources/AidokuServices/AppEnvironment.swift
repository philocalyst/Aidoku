//
//  AppEnvironment.swift
//  AidokuServices
//
//  Composition root: holds every service protocol facade + shared event bus.
//

import AidokuDomain
import AidokuImages
import AidokuNetworking
import AidokuPersistence
import Foundation

/// Application service graph injected into the SCUI shell and view models.
public struct AppEnvironment: Sendable {
    public let paths: AppPaths
    public let eventBus: AppEventBus

    public let library: any LibraryServing
    public let history: any HistoryServing
    public let sources: any SourceServing
    public let downloads: any DownloadServing
    public let backups: any BackupServing
    public let trackers: any TrackerServing
    public let images: any ImageLoading

    /// Concrete live stack when bootstrapped via `live` / `LiveServiceStack`.
    /// `nil` for preview / mock environments.
    public let stack: LiveServiceStack?

    public init(
        paths: AppPaths,
        eventBus: AppEventBus,
        library: any LibraryServing,
        history: any HistoryServing,
        sources: any SourceServing,
        downloads: any DownloadServing,
        backups: any BackupServing,
        trackers: any TrackerServing,
        images: any ImageLoading,
        stack: LiveServiceStack? = nil
    ) {
        self.paths = paths
        self.eventBus = eventBus
        self.library = library
        self.history = history
        self.sources = sources
        self.downloads = downloads
        self.backups = backups
        self.trackers = trackers
        self.images = images
        self.stack = stack
    }
}

// MARK: - Bootstrap

public extension AppEnvironment {
    /// Live environment: GRDB + NetworkClient + SourceService + real download/tracker engines.
    ///
    /// Prefer this over the in-memory facades for production apps.
    /// Injectable deps (network, database, challenge solver, loaders) live on `LiveBootstrapOptions`.
    static func live(
        options: LiveBootstrapOptions = .init()
    ) async throws -> AppEnvironment {
        let stack = try await LiveServiceStack.bootstrap(options)
        return stack.makeEnvironment()
    }

    /// Convenience live bootstrap with only path / event-bus overrides.
    static func live(
        paths: AppPaths = .standard(),
        eventBus: AppEventBus = AppEventBus(),
        images: (any ImageLoading)? = nil
    ) async throws -> AppEnvironment {
        var options = LiveBootstrapOptions(paths: paths, eventBus: eventBus)
        options.images = images
        return try await live(options: options)
    }

    /// Synchronous composition used by SCUI app entry points.
    ///
    /// - `seedDemoContent == true`: in-memory graph with `PreviewSampleData` (no I/O beyond paths).
    /// - `seedDemoContent == false`: GRDB-backed library/history/backups + real network image loader;
    ///   sources/downloads/trackers start empty and are swapped when the app finishes
    ///   `await live(options:)` warm-up. Never blocks the cooperative pool.
    ///
    /// Prefer `await live(options:)` for a fully wired production graph.
    static func live(seedDemoContent: Bool) throws -> AppEnvironment {
        if seedDemoContent {
            return .preview()
        }
        return try liveSyncPartial(options: .init())
    }

    /// Opens GRDB + network immediately (sync-safe). Source/download/tracker engines remain
    /// lightweight until the async `LiveServiceStack.bootstrap` path is used.
    static func liveSyncPartial(options: LiveBootstrapOptions = .init()) throws -> AppEnvironment {
        try options.paths.ensureDirectories()
        let eventBus = options.eventBus
        let paths = options.paths
        let database = try options.database ?? AppDatabase.open(at: paths.database)
        let network = options.network ?? AidokuNetworking.NetworkClient.shared

        let library = LiveLibraryService(database: database, eventBus: eventBus)
        let history = LiveHistoryService(database: database, eventBus: eventBus)
        let sources = InMemorySourceService(eventBus: eventBus)
        let downloads = InMemoryDownloadService(eventBus: eventBus)
        let backups = LiveBackupService(
            directory: paths.backups,
            database: database,
            eventBus: eventBus,
            appVersion: options.appVersion
        )
        let trackers = InMemoryTrackerService(eventBus: eventBus)
        let diskCache = try? AidokuImages.DiskCache(
            name: "images",
            sizeLimit: 500 * 1024 * 1024,
            baseDirectory: paths.imageCache
        )
        let images: any ImageLoading = options.images
            ?? NetworkImageLoader(network: network, diskCache: diskCache)

        return AppEnvironment(
            paths: paths,
            eventBus: eventBus,
            library: library,
            history: history,
            sources: sources,
            downloads: downloads,
            backups: backups,
            trackers: trackers,
            images: images,
            stack: nil
        )
    }

    /// Preview environment with sample library / source content for SCUI canvases.
    static func preview(
        paths: AppPaths = .temporary(named: "preview"),
        eventBus: AppEventBus = AppEventBus()
    ) -> AppEnvironment {
        try? paths.ensureDirectories()

        let library = InMemoryLibraryService(
            entries: [PreviewSampleData.sampleLibraryEntry],
            eventBus: eventBus
        )
        let history = InMemoryHistoryService(
            entries: [
                ChapterHistoryEntry(
                    chapterID: PreviewSampleData.sampleChapters[0].id,
                    progress: ReadingProgress(page: -1, completed: true)
                )
            ],
            eventBus: eventBus
        )
        let sources = InMemorySourceService(
            sources: [PreviewSampleData.localSource, PreviewSampleData.demoSource],
            manga: [PreviewSampleData.sampleManga],
            chapters: [PreviewSampleData.sampleManga.id: PreviewSampleData.sampleChapters],
            eventBus: eventBus
        )
        let downloads = InMemoryDownloadService(eventBus: eventBus)
        let backups = InMemoryBackupService(directory: paths.backups, eventBus: eventBus)
        let trackers = InMemoryTrackerService(
            loggedInTrackerIDs: ["anilist"],
            eventBus: eventBus
        )

        return AppEnvironment(
            paths: paths,
            eventBus: eventBus,
            library: library,
            history: history,
            sources: sources,
            downloads: downloads,
            backups: backups,
            trackers: trackers,
            images: StubImageLoader()
        )
    }

    /// Fully injectable mock environment for unit tests (in-memory facades by default).
    static func mock(
        paths: AppPaths = .temporary(named: "mock"),
        eventBus: AppEventBus = AppEventBus(),
        library: (any LibraryServing)? = nil,
        history: (any HistoryServing)? = nil,
        sources: (any SourceServing)? = nil,
        downloads: (any DownloadServing)? = nil,
        backups: (any BackupServing)? = nil,
        trackers: (any TrackerServing)? = nil,
        images: (any ImageLoading)? = nil
    ) -> AppEnvironment {
        try? paths.ensureDirectories()

        return AppEnvironment(
            paths: paths,
            eventBus: eventBus,
            library: library ?? InMemoryLibraryService(eventBus: eventBus),
            history: history ?? InMemoryHistoryService(eventBus: eventBus),
            sources: sources ?? InMemorySourceService(eventBus: eventBus),
            downloads: downloads ?? InMemoryDownloadService(eventBus: eventBus),
            backups: backups ?? InMemoryBackupService(directory: paths.backups, eventBus: eventBus),
            trackers: trackers ?? InMemoryTrackerService(eventBus: eventBus),
            images: images ?? NullImageLoader()
        )
    }
}
