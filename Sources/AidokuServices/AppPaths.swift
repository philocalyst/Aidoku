//
//  AppPaths.swift
//  AidokuServices
//
//  Well-known on-disk locations used when bootstrapping AppEnvironment.
//  Uses Foundation FileManager only — works on iOS, macOS, Linux, and Windows.
//

import Foundation

#if canImport(AidokuPlatform)
import AidokuPlatform
#endif

/// Application data layout (documents / caches / feature directories).
public struct AppPaths: Sendable, Hashable {
    public let root: URL
    public let cachesRoot: URL
    public let supportRoot: URL

    public init(root: URL, cachesRoot: URL? = nil, supportRoot: URL? = nil) {
        self.root = root
        self.cachesRoot = cachesRoot ?? root.appendingPathComponent("Caches", isDirectory: true)
        self.supportRoot = supportRoot ?? root.appendingPathComponent("Library", isDirectory: true)
    }

    public var documents: URL { root }
    public var library: URL { supportRoot }
    public var sources: URL { root.appendingPathComponent("Sources", isDirectory: true) }
    public var downloads: URL { root.appendingPathComponent("Downloads", isDirectory: true) }
    public var backups: URL { root.appendingPathComponent("Backups", isDirectory: true) }
    public var models: URL { root.appendingPathComponent("Models", isDirectory: true) }
    public var caches: URL { cachesRoot }
    public var logs: URL { root.appendingPathComponent("Logs", isDirectory: true) }
    public var database: URL { supportRoot.appendingPathComponent("Aidoku.sqlite", isDirectory: false) }
    public var settings: URL { supportRoot.appendingPathComponent("settings.json", isDirectory: false) }
    public var imageCache: URL { cachesRoot.appendingPathComponent("Images", isDirectory: true) }

    /// Create missing directories (idempotent). Safe on Windows via FileManager.
    public func ensureDirectories(fileManager: FileManager = .default) throws {
        let dirs = [library, sources, downloads, backups, models, caches, logs, imageCache]
        for url in dirs {
            if fileManager.fileExists(atPath: url.path) { continue }
            try fileManager.createDirectory(at: url, withIntermediateDirectories: true)
        }
    }

    /// Standard documents + support layout for the current host OS.
    ///
    /// - Apple: sandboxed Documents / Caches / Application Support
    /// - Linux: XDG-style paths via FileManager when available
    /// - Windows: known-folder mappings via FileManager (no Unix-only hardcodes)
    public static func standard(
        bundleIdentifier: String = "xyz.skitty.Aidoku",
        fileManager: FileManager = .default
    ) -> AppPaths {
        #if canImport(AidokuPlatform)
        let platform = AidokuPlatform.AppPaths.default(
            bundleIdentifier: bundleIdentifier,
            fileManager: fileManager
        )
        return AppPaths(
            root: platform.documents,
            cachesRoot: platform.caches,
            supportRoot: platform.applicationSupport
        )
        #else
        let docs = firstURL(for: .documentDirectory, fileManager: fileManager)
            ?? fileManager.homeDirectoryForCurrentUser
                .appendingPathComponent("Documents", isDirectory: true)
                .appendingPathComponent(bundleIdentifier, isDirectory: true)
        let caches = firstURL(for: .cachesDirectory, fileManager: fileManager)
            ?? fileManager.temporaryDirectory
                .appendingPathComponent(bundleIdentifier, isDirectory: true)
        let support = firstURL(for: .applicationSupportDirectory, fileManager: fileManager)
            ?? fileManager.homeDirectoryForCurrentUser
                .appendingPathComponent("Application Support", isDirectory: true)
        return AppPaths(
            root: docs,
            cachesRoot: caches.appendingPathComponent(bundleIdentifier, isDirectory: true),
            supportRoot: support.appendingPathComponent(bundleIdentifier, isDirectory: true)
        )
        #endif
    }

    /// Isolated temporary root — ideal for tests and previews.
    public static func temporary(
        named name: String = UUID().uuidString,
        fileManager: FileManager = .default
    ) -> AppPaths {
        let url = fileManager.temporaryDirectory
            .appendingPathComponent("Aidoku-\(name)", isDirectory: true)
        return AppPaths(root: url, cachesRoot: url.appendingPathComponent("Caches", isDirectory: true), supportRoot: url.appendingPathComponent("Library", isDirectory: true))
    }

    private static func firstURL(
        for directory: FileManager.SearchPathDirectory,
        fileManager: FileManager
    ) -> URL? {
        fileManager.urls(for: directory, in: .userDomainMask).first
    }
}
