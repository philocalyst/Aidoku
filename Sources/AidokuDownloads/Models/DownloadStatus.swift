//
//  DownloadStatus.swift
//  AidokuDownloads
//

import Foundation

/// Lifecycle state for a single chapter download (raw values match the legacy enum).
public enum DownloadStatus: Int, Codable, Sendable, Equatable, Hashable {
    case none = 0
    case queued
    case downloading
    case paused
    case cancelled
    case finished
    case failed
}
