//
//  DownloadStatus.swift
//  AidokuDomain
//

/// Lifecycle state of a chapter download.
public enum DownloadStatus: Int, Codable, Sendable, CaseIterable, Hashable {
    case none = 0
    case queued
    case downloading
    case paused
    case cancelled
    case finished
    case failed

    public var isActive: Bool {
        switch self {
        case .queued, .downloading: true
        default: false
        }
    }

    public var isTerminal: Bool {
        switch self {
        case .cancelled, .finished, .failed, .none: true
        default: false
        }
    }
}
