//
//  LiveServiceStack.swift
//  AidokuServices
//
//  Holds the concrete production actors/services constructed by `AppEnvironment.live`.
//

import AidokuBackup
import AidokuDomain
import AidokuDownloads
import AidokuImages
import AidokuNetworking
import AidokuPersistence
import AidokuSources
import AidokuTracking
import AidokuUpscale
import Foundation

/// Injectable dependencies for building a live service graph.
public struct LiveBootstrapOptions: Sendable {
    public var paths: AppPaths
    public var eventBus: AppEventBus
    public var appVersion: String
    public var network: AidokuNetworking.NetworkClient?
    public var database: AppDatabase?
    public var challengeSolver: (any ChallengeSolver)?
    public var images: (any ImageLoading)?
    public var upscaleEngine: (any UpscaleEngine)?
    public var modernSourceLoader: (@Sendable (URL) async throws -> InstalledSource)?
    public var legacySourceLoader: (@Sendable (URL, SourcePackageManifest?) async throws -> InstalledSource)?

    public init(
        paths: AppPaths = .standard(),
        eventBus: AppEventBus = AppEventBus(),
        appVersion: String = "0.0.0",
        network: AidokuNetworking.NetworkClient? = nil,
        database: AppDatabase? = nil,
        challengeSolver: (any ChallengeSolver)? = nil,
        images: (any ImageLoading)? = nil,
        upscaleEngine: (any UpscaleEngine)? = nil,
        modernSourceLoader: (@Sendable (URL) async throws -> InstalledSource)? = nil,
        legacySourceLoader: (@Sendable (URL, SourcePackageManifest?) async throws -> InstalledSource)? = nil
    ) {
        self.paths = paths
        self.eventBus = eventBus
        self.appVersion = appVersion
        self.network = network
        self.database = database
        self.challengeSolver = challengeSolver
        self.images = images
        self.upscaleEngine = upscaleEngine
        self.modernSourceLoader = modernSourceLoader
        self.legacySourceLoader = legacySourceLoader
    }
}

/// Concrete production service graph (actors + GRDB).
public struct LiveServiceStack: Sendable {
    public let paths: AppPaths
    public let eventBus: AppEventBus
    public let database: AppDatabase
    public let network: AidokuNetworking.NetworkClient
    public let settings: AidokuSources.FileSettingsStore
    public let sourceService: AidokuSources.SourceService
    public let downloadService: AidokuDownloads.DownloadService
    public let trackerService: AidokuTracking.TrackerService
    public let trackStore: PersistenceTrackStore
    public let imageLoader: AidokuImages.ImageLoader
    public let upscaleEngine: any UpscaleEngine
    public let backupEngine: AidokuBackup.BackupService

    public let library: LiveLibraryService
    public let history: LiveHistoryService
    public let sources: LiveSourceService
    public let downloads: LiveDownloadService
    public let backups: LiveBackupService
    public let trackers: LiveTrackerService
    public let images: any ImageLoading

    /// Build a fully wired stack with real engines.
    ///
    /// Async steps: challenge solver install, source reload, download queue restore, event fan-out.
    /// No semaphores / busy-wait — only cooperative `await`.
    public static func bootstrap(_ options: LiveBootstrapOptions = .init()) async throws -> LiveServiceStack {
        try options.paths.ensureDirectories()

        let eventBus = options.eventBus
        let paths = options.paths

        let network = options.network ?? AidokuNetworking.NetworkClient.shared
        if let solver = options.challengeSolver {
            await network.setChallengeSolver(solver)
        }

        let database = try options.database ?? AppDatabase.open(at: paths.database)

        let settings = AidokuSources.FileSettingsStore(fileURL: paths.settings)
        let fileStore = AidokuSources.SourceFileStore(rootDirectory: paths.sources)
        let sourcesNetwork = AidokuSources.BridgedNetworkClient(client: network)

        let sourceService = AidokuSources.SourceService(
            fileStore: fileStore,
            settings: settings,
            network: sourcesNetwork,
            eventBus: eventBus
        )
        if let modern = options.modernSourceLoader {
            await sourceService.setModernSourceLoader(modern)
        }
        if let legacy = options.legacySourceLoader {
            await sourceService.setLegacySourceLoader(legacy)
        }
        await sourceService.load()

        let pageProvider = SourcePageProvider(sourceService: sourceService)
        let httpClient = NetworkHTTPClient(network: network)
        let queueStore = AidokuDownloads.FileQueueStateStore(
            url: paths.library.appendingPathComponent("downloadQueue.json")
        )
        let downloadService = AidokuDownloads.DownloadService(
            directory: paths.downloads,
            pageProvider: pageProvider,
            httpClient: httpClient,
            archiveWriter: AidokuDownloads.NoOpArchiveWriter(),
            queueStateStore: queueStore,
            backgroundScheduler: AidokuDownloads.NoOpBackgroundScheduler(),
            eventHub: AidokuDownloads.DownloadEventHub(),
            configuration: .default
        )
        await downloadService.prepare()
        await downloadService.loadQueueState()

        let trackStore = PersistenceTrackStore(
            database: database,
            pageStateURL: paths.library.appendingPathComponent("pageTracking.json")
        )
        let historyProvider = PersistenceHistoryProvider(database: database)
        let keyValue = SettingsKeyValueStore(settings: settings)
        let pageState = await trackStore.loadPageTrackingState()
        let trackerService = AidokuTracking.TrackerFactory.makeService(
            network: NetworkSessionBridge(network: network),
            store: keyValue,
            trackStore: trackStore,
            history: historyProvider,
            eventBus: eventBus,
            pageTrackingState: pageState
        )

        let diskCache = try? AidokuImages.DiskCache(
            name: "images",
            sizeLimit: 500 * 1024 * 1024,
            baseDirectory: paths.imageCache
        )
        let imageDataLoader = NetworkImageDataLoader(network: network)
        let imageLoader = AidokuImages.ImageLoader(
            memoryCache: AidokuImages.MemoryCache(costLimit: 100 * 1024 * 1024, countLimit: 1_000),
            diskCache: diskCache,
            dataLoader: imageDataLoader
        )

        let upscaleEngine: any UpscaleEngine = options.upscaleEngine ?? AidokuUpscale.NullUpscaleEngine()

        let backupEngine = AidokuBackup.BackupService(
            directory: paths.backups,
            backgroundScheduler: AidokuBackup.NoOpBackgroundScheduler(),
            eventHub: AidokuBackup.BackupEventHub()
        )

        let library = LiveLibraryService(database: database, eventBus: eventBus)
        let history = LiveHistoryService(database: database, eventBus: eventBus)
        let sources = LiveSourceService(sourceService: sourceService, eventBus: eventBus)

        let lookup = LiveDownloadService.MetadataLookup(
            mangaTitle: { id in
                try? database.manga.get(id: id)?.title
            },
            mangaCover: { id in
                try? database.manga.get(id: id)?.coverURL
            },
            chapter: { id in
                try? database.chapter.get(id: id)
            }
        )
        let downloads = LiveDownloadService(
            downloadService: downloadService,
            lookup: lookup,
            eventBus: eventBus
        )
        await downloads.startEventForwarding()

        let backups = LiveBackupService(
            directory: paths.backups,
            database: database,
            eventBus: eventBus,
            settingsProvider: {
                await Self.exportSettings(from: settings)
            },
            sourceListProvider: {
                let snapshot = await sourceService.snapshot()
                return snapshot.sourceListURLs.map(\.absoluteString)
            },
            appVersion: options.appVersion
        )

        let trackers = LiveTrackerService(
            trackerService: trackerService,
            trackStore: trackStore,
            eventBus: eventBus
        )

        let images: any ImageLoading = options.images
            ?? NetworkImageLoader(network: network, diskCache: diskCache)

        return LiveServiceStack(
            paths: paths,
            eventBus: eventBus,
            database: database,
            network: network,
            settings: settings,
            sourceService: sourceService,
            downloadService: downloadService,
            trackerService: trackerService,
            trackStore: trackStore,
            imageLoader: imageLoader,
            upscaleEngine: upscaleEngine,
            backupEngine: backupEngine,
            library: library,
            history: history,
            sources: sources,
            downloads: downloads,
            backups: backups,
            trackers: trackers,
            images: images
        )
    }

    public func makeEnvironment() -> AppEnvironment {
        AppEnvironment(
            paths: paths,
            eventBus: eventBus,
            library: library,
            history: history,
            sources: sources,
            downloads: downloads,
            backups: backups,
            trackers: trackers,
            images: images,
            stack: self
        )
    }

    private static func exportSettings(from settings: AidokuSources.FileSettingsStore) async -> [String: AidokuPersistence.JsonAnyValue]? {
        let keys = await settings.allKeys()
        guard !keys.isEmpty else { return nil }
        var result: [String: AidokuPersistence.JsonAnyValue] = [:]
        for key in keys {
            if let value = await settings.getString(key) {
                result[key] = .string(value)
            } else if let value = await settings.getBool(key) {
                result[key] = .bool(value)
            } else if let value = await settings.getDouble(key) {
                result[key] = .double(value)
            } else if let value = await settings.getInt(key) {
                result[key] = .int(value)
            } else if let value = await settings.getStringArray(key) {
                result[key] = .array(value)
            }
        }
        return result.isEmpty ? nil : result
    }
}

// MARK: - Small bridges

/// AidokuDownloads HTTPClient over AidokuNetworking.NetworkClient.
public struct NetworkHTTPClient: AidokuDownloads.HTTPClient {
    private let network: AidokuNetworking.NetworkClient

    public init(network: AidokuNetworking.NetworkClient) {
        self.network = network
    }

    public func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        guard let url = request.url else {
            throw AidokuError.network("Missing URL")
        }
        var headers: [String: String] = [:]
        if let fields = request.allHTTPHeaderFields {
            headers = fields
        }
        let method = AidokuNetworking.HTTPMethod(rawValue: request.httpMethod ?? "GET") ?? .get
        let netRequest = AidokuNetworking.NetworkRequest(
            url: url,
            method: method,
            headers: headers,
            body: request.httpBody
        )
        let response = try await network.data(for: netRequest)
        let http = HTTPURLResponse(
            url: response.url ?? url,
            statusCode: response.statusCode,
            httpVersion: "HTTP/1.1",
            headerFields: response.headers
        )!
        return (response.data, http)
    }
}

/// AidokuTracking NetworkSession over AidokuNetworking.NetworkClient.
public struct NetworkSessionBridge: NetworkSession {
    private let network: AidokuNetworking.NetworkClient

    public init(network: AidokuNetworking.NetworkClient) {
        self.network = network
    }

    public func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await NetworkHTTPClient(network: network).data(for: request)
    }
}

/// ImageDataLoading over AidokuNetworking.NetworkClient.
public struct NetworkImageDataLoader: AidokuImages.ImageDataLoading {
    private let network: AidokuNetworking.NetworkClient

    public init(network: AidokuNetworking.NetworkClient) {
        self.network = network
    }

    public func data(for request: AidokuImages.ImageRequest) async throws -> (Data, HTTPURLResponse?) {
        switch request.source {
        case let .data(data):
            return (data, nil)
        case let .file(url):
            return (try Data(contentsOf: url), nil)
        case let .url(url):
            if let urlRequest = request.urlRequest {
                let (data, response) = try await NetworkHTTPClient(network: network).data(for: urlRequest)
                return (data, response as? HTTPURLResponse)
            }
            let response = try await network.data(for: .get(url))
            let http = HTTPURLResponse(
                url: response.url ?? url,
                statusCode: response.statusCode,
                httpVersion: "HTTP/1.1",
                headerFields: response.headers
            )
            return (response.data, http)
        }
    }
}

/// KeyValueStore backed by FileSettingsStore.
public actor SettingsKeyValueStore: KeyValueStore {
    private let settings: AidokuSources.FileSettingsStore

    public init(settings: AidokuSources.FileSettingsStore) {
        self.settings = settings
    }

    public func string(forKey key: String) async -> String? {
        await settings.getString(key)
    }

    public func setString(_ value: String?, forKey key: String) async {
        await settings.set(value, forKey: key)
    }

    public func data(forKey key: String) async -> Data? {
        await settings.getData(key)
    }

    public func setData(_ value: Data?, forKey key: String) async {
        await settings.set(value, forKey: key)
    }

    public func bool(forKey key: String) async -> Bool {
        await settings.getBool(key) ?? false
    }

    public func setBool(_ value: Bool, forKey key: String) async {
        await settings.set(value, forKey: key)
    }

    public func integer(forKey key: String) async -> Int {
        await settings.getInt(key) ?? 0
    }

    public func setInteger(_ value: Int, forKey key: String) async {
        await settings.set(value, forKey: key)
    }

    public func stringArray(forKey key: String) async -> [String]? {
        await settings.getStringArray(key)
    }

    public func remove(forKey key: String) async {
        await settings.removeObject(forKey: key)
    }
}
