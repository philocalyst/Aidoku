//
//  DownloadHelpers.swift
//  AidokuNetworking
//

import Foundation

/// Options controlling download-to-file behavior.
public struct DownloadOptions: Sendable, Hashable, Equatable {
    /// Create intermediate directories as needed.
    public var createIntermediateDirectories: Bool
    /// Replace an existing file at the destination.
    public var removeExisting: Bool
    /// Write using an atomic temporary swap when supported.
    public var atomic: Bool
    /// When false (default), non-2xx responses throw `NetworkError.http`.
    public var allowNonSuccessStatus: Bool

    public init(
        createIntermediateDirectories: Bool = true,
        removeExisting: Bool = true,
        atomic: Bool = true,
        allowNonSuccessStatus: Bool = false
    ) {
        self.createIntermediateDirectories = createIntermediateDirectories
        self.removeExisting = removeExisting
        self.atomic = atomic
        self.allowNonSuccessStatus = allowNonSuccessStatus
    }

    public static let `default` = DownloadOptions()
}

/// Result of a download-to-file operation.
public struct DownloadResult: Sendable, Hashable {
    public let fileURL: URL
    public let response: NetworkResponse
    public let bytesWritten: Int

    public init(fileURL: URL, response: NetworkResponse) {
        self.fileURL = fileURL
        self.response = response
        self.bytesWritten = response.data.count
    }
}

/// Pure file helpers used by `NetworkClient` download APIs.
public enum DownloadHelpers: Sendable {
    /// Write `data` to `destinationURL` according to `options`.
    public static func write(
        data: Data,
        to destinationURL: URL,
        options: DownloadOptions = .default
    ) throws {
        let fm = FileManager.default
        let directory = destinationURL.deletingLastPathComponent()

        if options.createIntermediateDirectories {
            try fm.createDirectory(at: directory, withIntermediateDirectories: true)
        }

        if options.removeExisting, fm.fileExists(atPath: destinationURL.path) {
            try fm.removeItem(at: destinationURL)
        }

        if options.atomic {
            try data.write(to: destinationURL, options: .atomic)
        } else {
            try data.write(to: destinationURL)
        }
    }

    /// Unique temporary file URL, optionally with a preferred name / extension.
    public static func makeTemporaryFileURL(
        preferredFilename: String? = nil,
        fileExtension: String? = nil
    ) -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("AidokuNetworking", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let name: String
        if let preferredFilename, !preferredFilename.isEmpty {
            name = preferredFilename
        } else {
            name = UUID().uuidString
        }

        var url = directory.appendingPathComponent(name, isDirectory: false)
        if let fileExtension, !fileExtension.isEmpty, url.pathExtension.isEmpty {
            url = url.appendingPathExtension(fileExtension)
        }
        return url
    }

    /// Best-effort filename from response headers / URL.
    public static func suggestedFilename(
        for response: NetworkResponse,
        fallback: String = UUID().uuidString
    ) -> String {
        if let disposition = response.value(forHeader: "Content-Disposition"),
           let name = parseFilename(fromContentDisposition: disposition)
        {
            return name
        }
        if let url = response.url, !url.lastPathComponent.isEmpty, url.lastPathComponent != "/" {
            return url.lastPathComponent
        }
        return fallback
    }

    private static func parseFilename(fromContentDisposition header: String) -> String? {
        // filename="foo.bar" or filename=foo.bar
        let parts = header.split(separator: ";").map {
            $0.trimmingCharacters(in: .whitespaces)
        }
        for part in parts {
            let lower = part.lowercased()
            guard lower.hasPrefix("filename=") else { continue }
            var value = String(part.dropFirst("filename=".count))
            if value.hasPrefix("\"") && value.hasSuffix("\"") && value.count >= 2 {
                value = String(value.dropFirst().dropLast())
            }
            if !value.isEmpty { return value }
        }
        return nil
    }
}
