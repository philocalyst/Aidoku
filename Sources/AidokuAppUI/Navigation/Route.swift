//
//  Route.swift
//  AidokuAppUI
//

import AidokuDomain
import Foundation

/// Type-safe navigation destinations for the SCUI shell.
public enum Route: Codable, Hashable, Sendable {
    // Tabs / roots
    case library
    case browse
    case search
    case history
    case settings

    // Source / browse
    case sourceHome(sourceKey: String)
    case addSource
    case komgaSetup
    case kavitaSetup
    case suwayomiSetup
    case localSetup

    // Manga / reader
    case manga(MangaID)
    case chapterList(MangaID)
    case reader(ChapterID)

    // Settings pages
    case settingsPage(SettingPageID)
    case backups
    case backupCreate
    case downloads
    case downloadedManga(mangaKey: String)
    case categories
    case insights
    case tracking
    case about
    case tapZones
    case sourceLists

    // Migration
    case migrateSources
    case migrateSelectSeries(sourceKey: String)
    case migrateSelectDestination(manga: MangaID)
    case migrateResults

    public var title: String {
        switch self {
        case .library: "Library"
        case .browse: "Browse"
        case .search: "Search"
        case .history: "History"
        case .settings: "Settings"
        case .sourceHome: "Source"
        case .addSource: "Add Source"
        case .komgaSetup: "Komga"
        case .kavitaSetup: "Kavita"
        case .suwayomiSetup: "Suwayomi"
        case .localSetup: "Local"
        case .manga: "Manga"
        case .chapterList: "Chapters"
        case .reader: "Reader"
        case .settingsPage(let id): id.title
        case .backups: "Backups"
        case .backupCreate: "Create Backup"
        case .downloads: "Downloads"
        case .downloadedManga: "Downloaded"
        case .categories: "Categories"
        case .insights: "Insights"
        case .tracking: "Tracking"
        case .about: "About"
        case .tapZones: "Tap Zones"
        case .sourceLists: "Source Lists"
        case .migrateSources: "Migrate Sources"
        case .migrateSelectSeries: "Select Series"
        case .migrateSelectDestination: "Select Destination"
        case .migrateResults: "Migration Results"
        }
    }
}

/// Identifiers for nested settings pages driven by the SettingDescriptor engine.
public enum SettingPageID: String, Codable, Hashable, Sendable, CaseIterable {
    case appearance
    case library
    case reader
    case tracking
    case icloud
    case advanced
    case about
    case insights
    case sourceLists
    case backups
    case downloads
    case categories
    case filterGroups
    case tapZones

    public var title: String {
        switch self {
        case .appearance: "Appearance"
        case .library: "Library"
        case .reader: "Reader"
        case .tracking: "Tracking"
        case .icloud: "iCloud Sync"
        case .advanced: "Advanced"
        case .about: "About"
        case .insights: "Insights"
        case .sourceLists: "Source Lists"
        case .backups: "Backups"
        case .downloads: "Downloads"
        case .categories: "Categories"
        case .filterGroups: "Filter Groups"
        case .tapZones: "Tap Zones"
        }
    }
}
