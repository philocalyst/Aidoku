//
//  AppServices.swift
//  AidokuAppUI
//

import Foundation
import SwiftCrossUI

/// Bundle of mockable services injected into the SCUI tree.
@MainActor
public final class AppServices: ObservableObject {
    public let library: any LibraryServing
    public let sources: any SourceServing
    public let history: any HistoryServing
    public let downloads: any DownloadServing
    public let backups: any BackupServing
    public let tracking: any TrackingServing
    public let insights: any InsightsServing
    public let sourceLists: any SourceListServing
    public let settings: any SettingsServing

    public init(
        library: any LibraryServing = MockLibraryService(),
        sources: any SourceServing = MockSourceService(),
        history: any HistoryServing = MockHistoryService(),
        downloads: any DownloadServing = MockDownloadService(),
        backups: any BackupServing = MockBackupService(),
        tracking: any TrackingServing = MockTrackingService(),
        insights: any InsightsServing = MockInsightsService(),
        sourceLists: any SourceListServing = MockSourceListService(),
        settings: any SettingsServing = MockSettingsService()
    ) {
        self.library = library
        self.sources = sources
        self.history = history
        self.downloads = downloads
        self.backups = backups
        self.tracking = tracking
        self.insights = insights
        self.sourceLists = sourceLists
        self.settings = settings
    }

    /// Pure mock graph (no AidokuServices dependency).
    @MainActor
    public static func mock() -> AppServices { AppServices() }

    /// Prefer a live/preview `AidokuServices` graph when the module is linked;
    /// otherwise fall back to in-module mocks.
    @MainActor
    public static func bootstrap(preferLive: Bool = true, seedDemoContent: Bool = true) -> AppServices {
        #if canImport(AidokuServices)
        if preferLive {
            if let live = try? AppServices.liveEnvironment(seedDemoContent: seedDemoContent) {
                return live
            }
            return AppServices.previewEnvironment()
        }
        #endif
        return .mock()
    }
}
