//
//  BackupOptions.swift
//  AidokuBackup
//

import Foundation

/// Selective inclusion flags for backup creation (mirrors legacy `BackupManager.BackupOptions`).
public struct BackupOptions: Sendable, Equatable, Hashable {
    public var automatic: Bool
    public var libraryEntries: Bool
    public var history: Bool
    public var chapters: Bool
    public var tracking: Bool
    public var readingSessions: Bool
    public var updates: Bool
    public var categories: Bool
    public var settings: Bool
    public var sourceLists: Bool
    public var sensitiveSettings: Bool

    public static let all = BackupOptions(
        automatic: false,
        libraryEntries: true,
        history: true,
        chapters: true,
        tracking: true,
        readingSessions: true,
        updates: true,
        categories: true,
        settings: true,
        sourceLists: true,
        sensitiveSettings: true
    )

    public static let libraryOnly = BackupOptions(
        automatic: false,
        libraryEntries: true,
        history: false,
        chapters: false,
        tracking: false,
        readingSessions: false,
        updates: false,
        categories: true,
        settings: false,
        sourceLists: false,
        sensitiveSettings: false
    )

    public init(
        automatic: Bool = false,
        libraryEntries: Bool,
        history: Bool,
        chapters: Bool,
        tracking: Bool,
        readingSessions: Bool,
        updates: Bool,
        categories: Bool,
        settings: Bool,
        sourceLists: Bool,
        sensitiveSettings: Bool
    ) {
        self.automatic = automatic
        self.libraryEntries = libraryEntries
        self.history = history
        self.chapters = chapters
        self.tracking = tracking
        self.readingSessions = readingSessions
        self.updates = updates
        self.categories = categories
        self.settings = settings
        self.sourceLists = sourceLists
        self.sensitiveSettings = sensitiveSettings
    }
}
