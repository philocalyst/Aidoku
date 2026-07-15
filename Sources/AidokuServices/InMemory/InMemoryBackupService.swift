//
//  InMemoryBackupService.swift
//  AidokuServices
//

import AidokuDomain
import Foundation

/// Local-folder backup list/create without CloudKit. Stores empty placeholder files.
public actor InMemoryBackupService: BackupServing {
    private let directory: URL
    private let eventBus: AppEventBus
    private let fileManager: FileManager
    private var backups: [BackupDescriptor]

    public init(
        directory: URL,
        eventBus: AppEventBus,
        fileManager: FileManager = .default
    ) {
        self.directory = directory
        self.eventBus = eventBus
        self.fileManager = fileManager
        self.backups = []
        if !fileManager.fileExists(atPath: directory.path) {
            try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        // Discover existing .aib files
        if let files = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) {
            self.backups = files
                .filter { $0.pathExtension == "aib" }
                .map { url in
                    let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey])
                        .contentModificationDate) ?? .now
                    return BackupDescriptor(name: url.deletingPathExtension().lastPathComponent, date: date, url: url)
                }
                .sorted { $0.date > $1.date }
        }
    }

    public func listBackups() async throws -> [BackupDescriptor] {
        backups.sorted { $0.date > $1.date }
    }

    public func createBackup(name: String, options: BackupOptions) async throws -> BackupDescriptor {
        _ = options
        if !fileManager.fileExists(atPath: directory.path) {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        let stamp = formatter.string(from: Date())
        let base = name.isEmpty ? "aidoku_\(stamp)" : name
        let url = directory.appendingPathComponent(base).appendingPathExtension("aib")
        // Placeholder payload until full Backup codec lands.
        let payload = Data("aidoku-backup-placeholder".utf8)
        try payload.write(to: url, options: .atomic)
        let descriptor = BackupDescriptor(name: base, date: .now, url: url)
        backups.append(descriptor)
        await eventBus.publish(.backupListChanged)
        return descriptor
    }

    public func importBackup(from url: URL) async throws {
        if !fileManager.fileExists(atPath: directory.path) {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        var target = directory.appendingPathComponent(url.lastPathComponent)
        if fileManager.fileExists(atPath: target.path) {
            let stem = target.deletingPathExtension().lastPathComponent + "_1"
            target = directory.appendingPathComponent(stem).appendingPathExtension(url.pathExtension)
        }
        try fileManager.copyItem(at: url, to: target)
        let descriptor = BackupDescriptor(
            name: target.deletingPathExtension().lastPathComponent,
            date: .now,
            url: target
        )
        backups.append(descriptor)
        await eventBus.publish(.backupListChanged)
    }

    public func deleteBackup(_ backup: BackupDescriptor) async throws {
        if fileManager.fileExists(atPath: backup.url.path) {
            try fileManager.removeItem(at: backup.url)
        }
        backups.removeAll { $0.url == backup.url }
        await eventBus.publish(.backupListChanged)
    }
}
