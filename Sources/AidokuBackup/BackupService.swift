//
//  BackupService.swift
//  AidokuBackup
//
//  Actor service for create / restore / list / delete of `.aib` backups.
//  No BGTaskScheduler, no CloudKit, no UIKit.
//

import Foundation

/// Events emitted by the backup service.
public enum BackupServiceEvent: Sendable, Hashable {
    case listChanged
    case created(URL)
    case deleted(URL)
    case restored
    case failed(String)
}

/// Fan-out publisher for backup lifecycle events.
public actor BackupEventHub {
    private var continuations: [UUID: AsyncStream<BackupServiceEvent>.Continuation] = [:]

    public init() {}

    public func subscribe() -> AsyncStream<BackupServiceEvent> {
        let id = UUID()
        return AsyncStream { continuation in
            continuations[id] = continuation
            continuation.onTermination = { [weak self] _ in
                Task { await self?.remove(id) }
            }
        }
    }

    public func publish(_ event: BackupServiceEvent) {
        for continuation in continuations.values {
            continuation.yield(event)
        }
    }

    private func remove(_ id: UUID) {
        continuations[id] = nil
    }
}

/// Manages on-disk backups under `Documents/Backups/` (or a custom directory).
public actor BackupService {
    public static let defaultDirectoryName = "Backups"
    public static let fileExtension = "aib"
    public static let maxAutoBackups = 4
    public static let backupTaskIdentifierSuffix = ".backup"

    public let directory: URL
    public let eventHub: BackupEventHub

    private let backgroundScheduler: any BackgroundScheduler

    public init(
        directory: URL? = nil,
        backgroundScheduler: any BackgroundScheduler = NoOpBackgroundScheduler(),
        eventHub: BackupEventHub = BackupEventHub()
    ) {
        let root = directory ?? FileManager.default
            .urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(Self.defaultDirectoryName, isDirectory: true)
        self.directory = root
        self.backgroundScheduler = backgroundScheduler
        self.eventHub = eventHub
        if !FileManager.default.fileExists(atPath: root.path) {
            try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        }
    }

    public func events() async -> AsyncStream<BackupServiceEvent> {
        await eventHub.subscribe()
    }

    // MARK: - List / load / delete

    /// Backup file URLs sorted by modification date (newest first).
    public func list() -> [URL] {
        contentsByDateModified(directory)
    }

    public func load(url: URL) -> Backup? {
        Backup.load(from: url)
    }

    public func delete(url: URL) throws {
        try FileManager.default.removeItem(at: url)
        awaitPublish(.deleted(url))
        awaitPublish(.listChanged)
    }

    public func rename(url: URL, name: String?) throws {
        guard var backup = Backup.load(from: url) else {
            throw BackupError.invalidBackup
        }
        backup.name = (name?.isEmpty ?? true) ? nil : name
        try save(backup: backup, url: url)
    }

    // MARK: - Create / save

    /// Build a `Backup` document from a content provider using selective options.
    public func createBackup(
        name: String = "",
        options: BackupOptions,
        provider: any BackupContentProvider
    ) async throws -> Backup {
        let sources = try await provider.sources()

        let library: [BackupLibraryManga] = if options.libraryEntries {
            try await provider.libraryEntries(includeCategories: options.categories)
        } else {
            []
        }
        let history: [BackupHistory] = if options.history {
            try await provider.history()
        } else {
            []
        }
        let manga: [BackupManga] = if options.libraryEntries {
            try await provider.manga()
        } else {
            []
        }
        let chapters: [BackupChapter] = if options.chapters {
            try await provider.chapters()
        } else {
            []
        }
        let trackItems: [BackupTrackItem] = if options.tracking {
            try await provider.trackItems()
        } else {
            []
        }
        let sessionItems: [BackupReadingSession] = if options.readingSessions {
            try await provider.readingSessions()
        } else {
            []
        }
        let updateItems: [BackupUpdate] = if options.updates {
            try await provider.updates()
        } else {
            []
        }
        let categories: [BackupCategory] = if options.categories {
            try await provider.categories()
        } else {
            []
        }
        let sourceLists = options.sourceLists ? (try await provider.sourceLists()) : []

        let settings: [String: JsonAnyValue]? = if options.settings {
            SettingsExport.exportSettings(
                from: try await provider.rawSettings(),
                includeSensitive: options.sensitiveSettings,
                sourceKeys: sources.map(\.id)
            )
        } else {
            nil
        }

        let version = await provider.appVersion()

        return Backup(
            library: library,
            history: history,
            manga: manga,
            chapters: chapters,
            trackItems: trackItems,
            readingSessions: sessionItems,
            updates: updateItems,
            categories: categories,
            sources: sources,
            sourceLists: sourceLists,
            settings: settings,
            date: Date(),
            name: name.isEmpty ? nil : name,
            automatic: options.automatic,
            version: version
        )
    }

    /// Create and write a new backup file.
    @discardableResult
    public func saveNewBackup(
        name: String = "",
        options: BackupOptions,
        provider: any BackupContentProvider
    ) async throws -> URL {
        let backup = try await createBackup(name: name, options: options, provider: provider)
        return try save(backup: backup)
    }

    /// Persist a backup as a binary plist `.aib` file.
    @discardableResult
    public func save(backup: Backup, url: URL? = nil) throws -> URL {
        try ensureDirectory()
        let data = try backup.encodeBinaryPlist()
        let target: URL
        if let url {
            target = url
        } else {
            let dateFormatter = DateFormatter()
            dateFormatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
            let fileName = "aidoku_\(dateFormatter.string(from: backup.date)).\(Self.fileExtension)"
            target = directory.appendingPathComponent(fileName)
        }
        try data.write(to: target, options: .atomic)
        awaitPublish(.created(target))
        awaitPublish(.listChanged)
        return target
    }

    /// Copy an external backup into the backups directory.
    public func importBackup(from url: URL) throws -> URL {
        try ensureDirectory()
        var targetLocation = directory.appendingPathComponent(url.lastPathComponent)
        while FileManager.default.fileExists(atPath: targetLocation.path) {
            let base = targetLocation.deletingPathExtension().lastPathComponent
            targetLocation = targetLocation
                .deletingLastPathComponent()
                .appendingPathComponent(base.appending("_1"))
                .appendingPathExtension(url.pathExtension)
        }

        let secured = url.startAccessingSecurityScopedResource()
        defer {
            if secured {
                url.stopAccessingSecurityScopedResource()
            }
        }

        do {
            try FileManager.default.copyItem(at: url, to: targetLocation)
            awaitPublish(.listChanged)
            return targetLocation
        } catch {
            throw BackupError.io(String(describing: error))
        }
    }

    // MARK: - Restore

    /// Restore a backup through a host-provided restorer.
    ///
    /// Ordering mirrors the legacy manager:
    /// manga + categories → library; history → chapters → updates/sessions; tracks; sources.
    public func restore(from backup: Backup, using restorer: any BackupRestorer) async throws {
        // Settings + source lists first (best-effort, parallel-safe).
        if let settings = backup.settings {
            let sourceKeyPrefixes = (backup.sources ?? []).map { "\($0.id)." }
            let filtered = SettingsExport.filterSettingsForRestore(
                settings,
                sourceKeyPrefixes: sourceKeyPrefixes
            )
            try await restorer.restoreSettings(filtered)
        }
        if let sourceLists = backup.sourceLists {
            try await restorer.restoreSourceLists(sourceLists)
        }

        // Phase 1: manga + categories
        if let manga = backup.manga {
            do {
                try await restorer.restoreManga(manga)
            } catch {
                throw BackupError.manga
            }
        }
        if let categories = backup.categories {
            do {
                try await restorer.restoreCategories(categories)
            } catch {
                throw BackupError.categories
            }
        }

        // Phase 2: library (depends on manga + categories)
        if let library = backup.library {
            do {
                try await restorer.restoreLibrary(library)
            } catch {
                throw BackupError.library
            }
        }

        // Phase 3: history
        if let history = backup.history {
            do {
                try await restorer.restoreHistory(history)
            } catch {
                throw BackupError.history
            }
        }

        // Phase 4: chapters (depends on history + library/manga)
        if let chapters = backup.chapters {
            do {
                try await restorer.restoreChapters(chapters)
            } catch {
                throw BackupError.chapters
            }
        }

        // Phase 5: updates + sessions (depend on chapters)
        if let updates = backup.updates {
            do {
                try await restorer.restoreUpdates(updates)
            } catch {
                throw BackupError.updates
            }
        }
        if let sessions = backup.readingSessions {
            let valid = sessions.filter(\.isValid)
            do {
                try await restorer.restoreReadingSessions(valid)
            } catch {
                throw BackupError.sessions
            }
        }

        // Phase 6: tracks + sources
        if let tracks = backup.trackItems {
            do {
                try await restorer.restoreTrackItems(tracks)
            } catch {
                throw BackupError.track
            }
        }
        if let sources = backup.sources {
            do {
                try await restorer.restoreSources(sources)
            } catch {
                throw BackupError.sources
            }
        }

        awaitPublish(.restored)
    }

    public func restore(from url: URL, using restorer: any BackupRestorer) async throws {
        guard let backup = Backup.load(from: url) else {
            throw BackupError.invalidBackup
        }
        try await restore(from: backup, using: restorer)
    }

    // MARK: - Automatic backups

    /// Schedule the next automatic backup via the injected `BackgroundScheduler` (no BGTaskScheduler).
    public func scheduleAutoBackup(
        enabled: Bool,
        lastBackup: Date,
        interval: TimeInterval
    ) async {
        guard enabled else {
            await backgroundScheduler.cancel(id: Self.backupTaskIdentifierSuffix)
            return
        }

        let nextUpdateTime = lastBackup.addingTimeInterval(interval)
        if nextUpdateTime < Date() {
            // Caller should create immediately; still re-schedule a future slot.
            try? await backgroundScheduler.schedule(
                id: Self.backupTaskIdentifierSuffix,
                earliestBeginDate: Date().addingTimeInterval(interval)
            )
        } else {
            try? await backgroundScheduler.schedule(
                id: Self.backupTaskIdentifierSuffix,
                earliestBeginDate: nextUpdateTime
            )
        }
    }

    /// Keep only the latest `maxAutoBackups` automatic backups.
    public func cleanUpAutoBackups(maxCount: Int = BackupService.maxAutoBackups) throws {
        var autoBackups: [(URL, Backup)] = []
        for backupURL in list() {
            if let backup = Backup.load(from: backupURL), backup.automatic ?? false {
                autoBackups.append((backupURL, backup))
            }
        }
        while autoBackups.count > maxCount {
            guard let oldest = autoBackups.min(by: { $0.1.date < $1.1.date }) else { break }
            try delete(url: oldest.0)
            autoBackups.removeAll { $0.0 == oldest.0 }
        }
    }

    // MARK: - Helpers

    private func ensureDirectory() throws {
        if !FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
    }

    private func contentsByDateModified(_ url: URL) -> [URL] {
        guard
            let urls = try? FileManager.default.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: [.contentModificationDateKey]
            )
        else {
            return []
        }
        return urls.sorted {
            let d0 = (try? $0.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
                ?? .distantPast
            let d1 = (try? $1.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
                ?? .distantPast
            return d0 > d1
        }
    }

    private func awaitPublish(_ event: BackupServiceEvent) {
        // Fire-and-forget publish on the event hub actor.
        Task { await eventHub.publish(event) }
    }
}

// MARK: - Interval helpers

public extension BackupService {
    /// Map legacy AutomaticBackups.interval string keys to seconds.
    static func intervalSeconds(for key: String?) -> TimeInterval {
        switch key {
        case "6hours": return 21_600
        case "12hours": return 43_200
        case "daily": return 86_400
        case "2days": return 172_800
        case "weekly": return 604_800
        default: return 0
        }
    }
}
