//
//  BackupServing.swift
//  AidokuServices
//

import Foundation

/// Local backup create / import / list (no CloudKit).
public protocol BackupServing: Sendable {
    func listBackups() async throws -> [BackupDescriptor]
    func createBackup(name: String, options: BackupOptions) async throws -> BackupDescriptor
    func importBackup(from url: URL) async throws
    func deleteBackup(_ backup: BackupDescriptor) async throws
}
