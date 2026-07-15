//
//  PageFetching.swift
//  AidokuDownloads
//

import Foundation

/// A single page to materialize into the chapter download directory.
public struct DownloadPage: Sendable, Equatable, Hashable {
    public enum Content: Sendable, Equatable, Hashable {
        /// Remote image URL (optionally with source-specific request context).
        case remote(url: URL, context: [String: String]?)
        /// Already-decoded image/binary bytes.
        case data(Data, fileExtension: String)
        /// Plain text page.
        case text(String)
        /// Base64-encoded image data (written as PNG by default).
        case base64(String, fileExtension: String)
    }

    public var content: Content
    public var hasDescription: Bool
    public var description: String?

    public init(
        content: Content,
        hasDescription: Bool = false,
        description: String? = nil
    ) {
        self.content = content
        self.hasDescription = hasDescription
        self.description = description
    }
}

/// Supplies pages and image requests for a chapter download.
///
/// Host apps implement this against their source runner (AidokuRunner, etc.).
public protocol PageProvider: Sendable {
    /// Resolve the ordered page list for a chapter.
    func pages(for download: Download) async throws -> [DownloadPage]

    /// Optionally rewrite the image request (auth headers, referer, etc.).
    func modifiedImageRequest(url: URL, context: [String: String]?) async -> URLRequest

    /// Optional post-download image processing (page interceptor). Return `nil` to keep original bytes.
    func processImageData(_ data: Data, url: URL, context: [String: String]?) async throws -> Data?

    /// Optional page description fetch when `hasDescription` is true but description is nil.
    func pageDescription(for page: DownloadPage, download: Download) async throws -> String?
}

public extension PageProvider {
    func modifiedImageRequest(url: URL, context: [String: String]?) async -> URLRequest {
        URLRequest(url: url)
    }

    func processImageData(_ data: Data, url: URL, context: [String: String]?) async throws -> Data? {
        nil
    }

    func pageDescription(for page: DownloadPage, download: Download) async throws -> String? {
        page.description
    }
}

/// Fetches raw bytes for a URL request (injectable for tests).
public protocol HTTPClient: Sendable {
    func data(for request: URLRequest) async throws -> (Data, URLResponse)
}

/// Production HTTP client using `URLSession.shared`.
public struct URLSessionHTTPClient: HTTPClient {
    public init() {}

    public func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await URLSession.shared.data(for: request)
    }
}

/// Writes CBZ archives from chapter directories.
public protocol ArchiveWriter: Sendable {
    func zipItem(at source: URL, to destination: URL) throws
}

#if canImport(ZIPFoundation)
import ZIPFoundation

/// CBZ writer backed by ZIPFoundation (`FileManager.zipItem`).
public struct ZIPFoundationArchiveWriter: ArchiveWriter {
    public init() {}

    public func zipItem(at source: URL, to destination: URL) throws {
        if destination.downloads_exists {
            try FileManager.default.removeItem(at: destination)
        }
        try FileManager.default.zipItem(at: source, to: destination, shouldKeepParent: false)
    }
}
#endif

/// No-op writer used when ZIPFoundation is unavailable or compression is disabled in tests.
public struct NoOpArchiveWriter: ArchiveWriter {
    public init() {}

    public func zipItem(at source: URL, to destination: URL) throws {
        throw DownloadError.compressionUnavailable
    }
}

public enum DownloadError: Error, Sendable, Equatable {
    case sourceUnavailable(String)
    case pageListEmpty
    case pageProcessorFailed
    case allPagesFailed
    case compressionUnavailable
    case io(String)
    case cancelled
}
