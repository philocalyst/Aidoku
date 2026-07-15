//
//  FilePickingService.swift
//  AidokuPlatform
//
//  Open / save multi-file picking with security-scoped resource handling.
//

import Foundation

/// Filter for file type selection dialogs.
public struct FileTypeFilter: Sendable, Hashable, Equatable {
    /// File extensions without leading dots (e.g. `["cbz", "zip"]`).
    public var extensions: [String]
    /// Uniform type identifiers when the platform supports UTType (e.g. `public.zip-archive`).
    public var utTypes: [String]

    public init(extensions: [String] = [], utTypes: [String] = []) {
        self.extensions = extensions
        self.utTypes = utTypes
    }

    public static let any = FileTypeFilter()
    public static let archives = FileTypeFilter(
        extensions: ["cbz", "cbr", "cb7", "cbt", "zip", "rar", "7z", "tar", "epub"],
        utTypes: ["public.zip-archive", "public.archive", "org.idpf.epub-container"]
    )
    public static let images = FileTypeFilter(
        extensions: ["png", "jpg", "jpeg", "webp", "gif", "heic"],
        utTypes: ["public.image"]
    )
    public static let json = FileTypeFilter(
        extensions: ["json"],
        utTypes: ["public.json"]
    )
}

/// A file returned from a picker, noting whether security-scoped access applies.
public struct PickedFile: Sendable, Equatable {
    public let url: URL
    /// `true` when the caller must call `startAccessingSecurityScopedResource`.
    public let requiresSecurityScope: Bool

    public init(url: URL, requiresSecurityScope: Bool) {
        self.url = url
        self.requiresSecurityScope = requiresSecurityScope
    }
}

/// Options for open-file dialogs.
public struct FileOpenOptions: Sendable, Equatable {
    public var allowedTypes: FileTypeFilter
    public var allowsMultipleSelection: Bool
    public var canChooseDirectories: Bool
    public var prompt: String?

    public init(
        allowedTypes: FileTypeFilter = .any,
        allowsMultipleSelection: Bool = true,
        canChooseDirectories: Bool = false,
        prompt: String? = nil
    ) {
        self.allowedTypes = allowedTypes
        self.allowsMultipleSelection = allowsMultipleSelection
        self.canChooseDirectories = canChooseDirectories
        self.prompt = prompt
    }
}

/// Options for save-file dialogs.
public struct FileSaveOptions: Sendable, Equatable {
    public var suggestedName: String
    public var allowedTypes: FileTypeFilter
    public var prompt: String?

    public init(
        suggestedName: String,
        allowedTypes: FileTypeFilter = .any,
        prompt: String? = nil
    ) {
        self.suggestedName = suggestedName
        self.allowedTypes = allowedTypes
        self.prompt = prompt
    }
}

/// Cross-platform file open/save service.
public protocol FilePickingService: Sendable {
    /// Present an open dialog and return selected files (empty if cancelled when `throwsOnCancel` is false).
    func openFiles(options: FileOpenOptions) async throws -> [PickedFile]

    /// Present a save dialog; writes `data` to the chosen location when provided.
    /// Returns the destination URL, or `nil` if cancelled.
    func saveFile(options: FileSaveOptions, data: Data?) async throws -> URL?

    /// Run `body` while holding security-scoped access when required.
    func withSecurityScopedAccess<T: Sendable>(
        to file: PickedFile,
        _ body: @Sendable (URL) async throws -> T
    ) async throws -> T
}

public extension FilePickingService {
    func openFiles(
        allowedTypes: FileTypeFilter = .any,
        allowsMultiple: Bool = true
    ) async throws -> [PickedFile] {
        try await openFiles(
            options: FileOpenOptions(
                allowedTypes: allowedTypes,
                allowsMultipleSelection: allowsMultiple
            )
        )
    }

    func withSecurityScopedAccess<T: Sendable>(
        to file: PickedFile,
        _ body: @Sendable (URL) async throws -> T
    ) async throws -> T {
        try await SecurityScopedAccess.withAccess(to: file, body)
    }
}
