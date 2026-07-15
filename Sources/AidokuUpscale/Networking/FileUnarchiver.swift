//
//  FileUnarchiver.swift
//  AidokuUpscale
//
//  Optional zip extraction for `.mlpackage` downloads.
//

import Foundation

/// Extracts an archive into a destination directory.
public protocol FileUnarchiver: Sendable {
    func unzipItem(at sourceURL: URL, to destinationURL: URL) throws
}

/// Placeholder that rejects zip extraction — wire ZIPFoundation (or similar) in the app target.
public struct UnsupportedFileUnarchiver: FileUnarchiver {
    public init() {}

    public func unzipItem(at sourceURL: URL, to destinationURL: URL) throws {
        throw UpscaleError.unsupported(
            "ZIP extraction not configured; cannot install \(sourceURL.lastPathComponent)"
        )
    }
}
