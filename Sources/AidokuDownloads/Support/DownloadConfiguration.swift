//
//  DownloadConfiguration.swift
//  AidokuDownloads
//

import Foundation

/// Runtime knobs for the download pipeline (legacy UserDefaults keys mapped here by the host app).
public struct DownloadConfiguration: Sendable, Equatable {
    /// When true, finished chapter directories are compressed to `.cbz` via the archive writer.
    public var compress: Bool
    /// When true, network pages are fetched with a TaskGroup fan-out.
    public var parallel: Bool
    /// Maximum concurrent page downloads when `parallel` is true.
    public var maxConcurrentPages: Int
    /// Maximum retries for a single page fetch.
    public var maxPageRetries: Int
    /// Base delay (seconds) for exponential backoff.
    public var retryBaseDelay: TimeInterval
    /// Cap for backoff / Retry-After delays.
    public var maxRetryDelay: TimeInterval

    public static let `default` = DownloadConfiguration(
        compress: false,
        parallel: true,
        maxConcurrentPages: 5,
        maxPageRetries: 3,
        retryBaseDelay: 1,
        maxRetryDelay: 60
    )

    public init(
        compress: Bool = false,
        parallel: Bool = true,
        maxConcurrentPages: Int = 5,
        maxPageRetries: Int = 3,
        retryBaseDelay: TimeInterval = 1,
        maxRetryDelay: TimeInterval = 60
    ) {
        self.compress = compress
        self.parallel = parallel
        self.maxConcurrentPages = maxConcurrentPages
        self.maxPageRetries = maxPageRetries
        self.retryBaseDelay = retryBaseDelay
        self.maxRetryDelay = maxRetryDelay
    }
}
