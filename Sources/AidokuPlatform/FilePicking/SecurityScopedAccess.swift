//
//  SecurityScopedAccess.swift
//  AidokuPlatform
//
//  Helpers for security-scoped bookmarks / resource access (Apple).
//

import Foundation

/// Utilities for security-scoped URL access and bookmark persistence.
public enum SecurityScopedAccess: Sendable {
    /// Execute `body` while holding security-scoped access when `file.requiresSecurityScope`.
    public static func withAccess<T: Sendable>(
        to file: PickedFile,
        _ body: @Sendable (URL) async throws -> T
    ) async throws -> T {
        try await withAccess(to: file.url, required: file.requiresSecurityScope, body)
    }

    /// Execute `body` while holding security-scoped access when `required` is true.
    public static func withAccess<T: Sendable>(
        to url: URL,
        required: Bool,
        _ body: @Sendable (URL) async throws -> T
    ) async throws -> T {
        var started = false
        if required {
            started = url.startAccessingSecurityScopedResource()
            if !started {
                // Still attempt the operation; some URLs do not need a scope.
            }
        }
        defer {
            if started {
                url.stopAccessingSecurityScopedResource()
            }
        }
        return try await body(url)
    }

    /// Create a security-scoped bookmark for later restoration (Apple platforms).
    public static func createBookmark(for url: URL, includingResourceValuesForKeys keys: [URLResourceKey]? = nil) throws -> Data {
#if os(iOS) || os(macOS) || os(tvOS) || os(visionOS)
        var started = url.startAccessingSecurityScopedResource()
        defer {
            if started {
                url.stopAccessingSecurityScopedResource()
            }
        }
        #if os(macOS)
        let options: URL.BookmarkCreationOptions = [.withSecurityScope]
        #else
        let options: URL.BookmarkCreationOptions = []
        #endif
        let keySet: Set<URLResourceKey>? = keys.map { Set($0) }
        return try url.bookmarkData(
            options: options,
            includingResourceValuesForKeys: keySet,
            relativeTo: nil
        )
#else
        _ = keys
        throw PlatformError.unsupported("Security-scoped bookmarks are only available on Apple platforms")
#endif
    }

    /// Resolve a previously created security-scoped bookmark.
    public static func resolveBookmark(
        _ data: Data,
        isStale: inout Bool
    ) throws -> URL {
#if os(iOS) || os(macOS) || os(tvOS) || os(visionOS)
        #if os(macOS)
        let options: URL.BookmarkResolutionOptions = [.withSecurityScope]
        #else
        let options: URL.BookmarkResolutionOptions = []
        #endif
        return try URL(
            resolvingBookmarkData: data,
            options: options,
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        )
#else
        _ = data
        isStale = false
        throw PlatformError.unsupported("Security-scoped bookmarks are only available on Apple platforms")
#endif
    }
}
