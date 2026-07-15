//
//  PathUtilities.swift
//  AidokuDownloads
//

import Foundation

/// File-system helpers matching the legacy Downloads directory layout.
///
/// Path APIs go through Foundation `FileManager` / `URL` so Windows, Linux, and
/// Apple hosts all resolve correctly (no Unix-only path hardcoding).
public enum PathUtilities {
    /// Characters stripped from path components (legacy + Windows-reserved).
    public static let invalidDirectoryCharacters: CharacterSet = {
        // `:` `/` legacy separators; `\ * ? " < > |` are invalid on Windows NTFS.
        var invalid = CharacterSet(charactersIn: ":/\\*?\"<>|")
        invalid.formUnion(.newlines)
        invalid.formUnion(.illegalCharacters)
        invalid.formUnion(.controlCharacters)
        return invalid
    }()

    /// Sanitize a path component the same way the production app does.
    public static func directoryName(_ value: String) -> String {
        value.components(separatedBy: invalidDirectoryCharacters).joined()
    }

    /// Returns true when `value` would be rewritten by sanitization (path-traversal / illegal chars).
    public static func isUnsafePathComponent(_ value: String) -> Bool {
        directoryName(value) != value
    }

    /// Documents directory with a portable fallback when the search path is empty.
    public static func documentDirectory(fileManager: FileManager = .default) -> URL {
        if let url = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first {
            return url
        }
        return fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Documents", isDirectory: true)
    }
}

public extension URL {
    var downloads_exists: Bool {
        FileManager.default.fileExists(atPath: path)
    }

    var downloads_isDirectory: Bool {
        (try? resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
    }

    var downloads_contents: [URL] {
        (try? FileManager.default.contentsOfDirectory(
            at: self,
            includingPropertiesForKeys: nil,
            options: .skipsHiddenFiles
        )) ?? []
    }

    func downloads_createDirectory() {
        try? FileManager.default.createDirectory(
            at: self,
            withIntermediateDirectories: true,
            attributes: nil
        )
    }

    func downloads_removeItem() {
        try? FileManager.default.removeItem(at: self)
    }

    /// Append a path component after stripping illegal directory characters.
    func appendingSafePathComponent(_ pathComponent: String) -> URL {
        appendingPathComponent(PathUtilities.directoryName(pathComponent))
    }
}

public extension FileManager {
    var downloads_documentDirectory: URL {
        PathUtilities.documentDirectory(fileManager: self)
    }
}

public extension Array {
    func downloads_chunked(into size: Int) -> [[Element]] {
        guard size > 0 else { return [self] }
        return stride(from: 0, to: count, by: size).map {
            Array(self[$0..<Swift.min($0 + size, count)])
        }
    }
}
