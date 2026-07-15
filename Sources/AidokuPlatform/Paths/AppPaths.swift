//
//  AppPaths.swift
//  AidokuPlatform
//
//  Cross-platform Application Support / Documents / Caches via FileManager.
//

import Foundation

/// Well-known application directories shared across platforms.
public struct AppPaths: Sendable, Equatable {
    public let applicationSupport: URL
    public let documents: URL
    public let caches: URL
    public let temporary: URL

    /// Bundle / reverse-DNS identifier used for nested support directories.
    public let bundleIdentifier: String

    public init(
        applicationSupport: URL,
        documents: URL,
        caches: URL,
        temporary: URL,
        bundleIdentifier: String
    ) {
        self.applicationSupport = applicationSupport
        self.documents = documents
        self.caches = caches
        self.temporary = temporary
        self.bundleIdentifier = bundleIdentifier
    }

    /// Resolves standard directories for the current process.
    ///
    /// On Linux/Windows, Foundation maps these to XDG / known-folder equivalents
    /// when available; otherwise falls back to the home directory layout.
    public static func `default`(
        bundleIdentifier: String = "xyz.skitty.Aidoku",
        fileManager: FileManager = .default
    ) -> AppPaths {
        // Prefer FileManager search paths so Windows known-folders / XDG / Apple containers all work.
        // Fallbacks use portable directory names (never hardcode `/tmp` or Unix-only layouts).
        let home = fileManager.homeDirectoryForCurrentUser
        let supportRoot = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? home.appendingPathComponent("Application Support", isDirectory: true)
        let documents = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? home.appendingPathComponent("Documents", isDirectory: true)
        let caches = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? home.appendingPathComponent("Caches", isDirectory: true)
        let temporary = fileManager.temporaryDirectory

        let applicationSupport = supportRoot.appendingPathComponent(bundleIdentifier, isDirectory: true)

        let paths = AppPaths(
            applicationSupport: applicationSupport,
            documents: documents,
            caches: caches.appendingPathComponent(bundleIdentifier, isDirectory: true),
            temporary: temporary,
            bundleIdentifier: bundleIdentifier
        )
        paths.ensureDirectoriesExist(fileManager: fileManager)
        return paths
    }

    /// Creates the standard directories if they do not already exist.
    public func ensureDirectoriesExist(fileManager: FileManager = .default) {
        for url in [applicationSupport, documents, caches, temporary] {
            if !fileManager.fileExists(atPath: url.path) {
                try? fileManager.createDirectory(at: url, withIntermediateDirectories: true)
            }
        }
    }

    /// Subdirectory under Application Support (created on demand).
    public func supportSubdirectory(_ components: String..., fileManager: FileManager = .default) -> URL {
        var url = applicationSupport
        for component in components {
            url = url.appendingPathComponent(component, isDirectory: true)
        }
        if !fileManager.fileExists(atPath: url.path) {
            try? fileManager.createDirectory(at: url, withIntermediateDirectories: true)
        }
        return url
    }

    /// Subdirectory under Caches (created on demand).
    public func cachesSubdirectory(_ components: String..., fileManager: FileManager = .default) -> URL {
        var url = caches
        for component in components {
            url = url.appendingPathComponent(component, isDirectory: true)
        }
        if !fileManager.fileExists(atPath: url.path) {
            try? fileManager.createDirectory(at: url, withIntermediateDirectories: true)
        }
        return url
    }
}

/// Protocol for injecting path resolution (tests / custom layouts).
public protocol PathsProviding: Sendable {
    var paths: AppPaths { get }
}

public struct DefaultPathsProvider: PathsProviding {
    public let paths: AppPaths

    public init(paths: AppPaths = .default()) {
        self.paths = paths
    }
}

/// No-op path provider that still returns valid filesystem locations.
public struct NullPathsProvider: PathsProviding {
    public let paths: AppPaths

    public init(paths: AppPaths = .default(bundleIdentifier: "xyz.skitty.Aidoku.null")) {
        self.paths = paths
    }
}
