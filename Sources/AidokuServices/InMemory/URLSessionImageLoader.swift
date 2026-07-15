//
//  URLSessionImageLoader.swift
//  AidokuServices
//

import AidokuDomain
import Foundation

/// Production image loader using `URLSession`.
public struct URLSessionImageLoader: ImageLoading {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func loadImage(from url: URL) async throws -> LoadedImage {
        if url.isFileURL {
            let data = try Data(contentsOf: url)
            return LoadedImage(data: data, sourceURL: url)
        }
        let (data, response) = try await session.data(from: url)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw AidokuError.network("HTTP \(http.statusCode) for \(url.absoluteString)")
        }
        return LoadedImage(data: data, mimeType: response.mimeType, sourceURL: url)
    }
}

/// Always-fails loader for hosts without network during unit tests.
public struct NullImageLoader: ImageLoading {
    public init() {}

    public func loadImage(from url: URL) async throws -> LoadedImage {
        throw AidokuError.unsupported("Image loading disabled (\(url.absoluteString))")
    }
}

/// Returns canned bytes for any URL (preview / mock).
public struct StubImageLoader: ImageLoading {
    private let data: Data
    private let mimeType: String?

    public init(data: Data = Data([0x89, 0x50, 0x4E, 0x47]), mimeType: String? = "image/png") {
        self.data = data
        self.mimeType = mimeType
    }

    public func loadImage(from url: URL) async throws -> LoadedImage {
        LoadedImage(data: data, mimeType: mimeType, sourceURL: url)
    }
}
