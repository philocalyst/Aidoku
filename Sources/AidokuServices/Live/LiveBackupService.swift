//
//  LiveBackupService.swift
//  AidokuServices
//
//  Local `.aib` backups via AidokuPersistence codecs + FileManager.
//  No CloudKit.
//

import AidokuDomain
import AidokuPersistence
import Foundation

/// Production `BackupServing` writing wire-compatible backups next to the GRDB store.
public actor LiveBackupService: BackupServing {
    private let directory: URL
    private let database: AppDatabase
    private let eventBus: AppEventBus
    private let settingsProvider: @Sendable () async -> [String: AidokuPersistence.JsonAnyValue]?
    private let sourceListProvider: @Sendable () async -> [String]
    private let appVersion: String
    private let fileManager: FileManager

    public init(
        directory: URL,
        database: AppDatabase,
        eventBus: AppEventBus,
        settingsProvider: @escaping @Sendable () async -> [String: AidokuPersistence.JsonAnyValue]? = { nil },
        sourceListProvider: @escaping @Sendable () async -> [String] = { [] },
        appVersion: String = "0.0.0",
        fileManager: FileManager = .default
    ) {
        self.directory = directory
        self.database = database
        self.eventBus = eventBus
        self.settingsProvider = settingsProvider
        self.sourceListProvider = sourceListProvider
        self.appVersion = appVersion
        self.fileManager = fileManager
        if !fileManager.fileExists(atPath: directory.path) {
            try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        }
    }

    public func listBackups() async throws -> [BackupDescriptor] {
        try ensureDirectory()
        let files = try fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        )
        return files
            .filter { $0.pathExtension.lowercased() == "aib" }
            .map { url in
                let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey])
                    .contentModificationDate) ?? .now
                let name = url.deletingPathExtension().lastPathComponent
                return BackupDescriptor(name: name, date: date, url: url)
            }
            .sorted { $0.date > $1.date }
    }

    public func createBackup(name: String, options: BackupOptions) async throws -> BackupDescriptor {
        try ensureDirectory()
        let settings = options.settings ? await settingsProvider() : nil
        let sourceLists = options.sources ? await sourceListProvider() : []

        let exportOptions = BackupExportOptions(
            automatic: false,
            libraryEntries: options.library,
            history: options.history,
            chapters: options.library,
            tracking: options.tracking,
            readingSessions: options.history,
            updates: options.library,
            categories: options.categories,
            sourceLists: sourceLists,
            settings: settings,
            name: name.isEmpty ? nil : name,
            version: appVersion
        )

        let exporter = BackupExporter(database: database)
        let backup: AidokuPersistence.Backup
        do {
            backup = try exporter.export(options: exportOptions)
        } catch {
            throw AidokuError.persistence(String(describing: error))
        }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        let stamp = formatter.string(from: Date())
        let base = name.isEmpty ? "aidoku_\(stamp)" : PathUtilitiesSafe.fileName(name)
        let url = directory.appendingPathComponent(base).appendingPathExtension("aib")

        do {
            let data = try backup.encodeBinaryPlist()
            try data.write(to: url, options: .atomic)
        } catch {
            throw AidokuError.io(String(describing: error))
        }

        let descriptor = BackupDescriptor(name: base, date: .now, url: url)
        await eventBus.publish(.backupListChanged)
        return descriptor
    }

    public func importBackup(from url: URL) async throws {
        try ensureDirectory()

        // Copy into the backups directory when the source is external.
        var target = url
        let isUnderDirectory = url.standardizedFileURL.path
            .hasPrefix(directory.standardizedFileURL.path)
        if !isUnderDirectory {
            target = directory.appendingPathComponent(url.lastPathComponent)
            if fileManager.fileExists(atPath: target.path) {
                let stem = target.deletingPathExtension().lastPathComponent + "_\(Int(Date().timeIntervalSince1970))"
                target = directory.appendingPathComponent(stem).appendingPathExtension(url.pathExtension)
            }
            do {
                try fileManager.copyItem(at: url, to: target)
            } catch {
                throw AidokuError.io(String(describing: error))
            }
        }

        let importer = BackupImporter(database: database)
        do {
            _ = try importer.importFrom(url: target)
        } catch {
            throw AidokuError.persistence(String(describing: error))
        }

        await eventBus.publish(.backupListChanged)
        await eventBus.publish(.libraryChanged)
        await eventBus.publish(.historyChanged(nil))
        await eventBus.publish(.categoriesChanged)
        await eventBus.publish(.sourcesChanged)
    }

    public func deleteBackup(_ backup: BackupDescriptor) async throws {
        if fileManager.fileExists(atPath: backup.url.path) {
            do {
                try fileManager.removeItem(at: backup.url)
            } catch {
                throw AidokuError.io(String(describing: error))
            }
        }
        await eventBus.publish(.backupListChanged)
    }

    private func ensureDirectory() throws {
        if !fileManager.fileExists(atPath: directory.path) {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        }
    }
}

/// Minimal filename sanitizer (portable — no Unix-only APIs).
private enum PathUtilitiesSafe {
    static func fileName(_ value: String) -> String {
        let invalid = CharacterSet(charactersIn: "/\\:?%*|\"<>")
        let cleaned = value.components(separatedBy: invalid).joined(separator: "_")
        return cleaned.isEmpty ? "backup" : cleaned
    }
}
