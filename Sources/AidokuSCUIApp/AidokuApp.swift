//
//  AidokuApp.swift
//  AidokuSCUIApp
//
//  Cross-platform entry point (SwiftCrossUI). Existing iOS UIKit app remains
//  on the Aidoku / AidokuApp targets until feature parity.
//

import AidokuAppUI
import DefaultBackend
import SwiftCrossUI

#if canImport(AidokuServices)
import AidokuServices
#endif

@main
struct AidokuSCUIApp: App {
    /// Composition root: prefer AidokuServices live graph (seeded for shell demo).
    private let services: AppServices

    init() {
        self.services = Self.makeServices()
    }

    var body: some Scene {
        WindowGroup("Aidoku") {
            AidokuRootView(services: services)
        }
        .defaultSize(width: 1100, height: 720)
    }

    @MainActor
    private static func makeServices() -> AppServices {
        #if canImport(AidokuServices)
        // seedDemoContent: true → PreviewSampleData in-memory graph (instant UI).
        // seedDemoContent: false → GRDB partial live (library/history/backups + network images).
        // Full async stack: `try await AppServices.liveEnvironmentFull()`.
        if let live = try? AppServices.liveEnvironment(seedDemoContent: true) {
            return live
        }
        return AppServices.previewEnvironment()
        #else
        return AppServices.mock()
        #endif
    }
}
