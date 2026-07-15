//
//  ImageDataLoading.swift
//  AidokuImages
//

import Foundation

/// Fetches raw image bytes for a request (network / custom loaders).
public protocol ImageDataLoading: Sendable {
    func data(for request: ImageRequest) async throws -> (Data, HTTPURLResponse?)
}

/// Default loader using `URLSession`.
public struct URLSessionImageDataLoader: ImageDataLoading {
    public let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func data(for request: ImageRequest) async throws -> (Data, HTTPURLResponse?) {
        switch request.source {
        case .data(let data):
            return (data, nil)
        case .file(let url):
            let data = try Data(contentsOf: url)
            return (data, nil)
        case .url(let url):
            let urlRequest = request.urlRequest ?? URLRequest(url: url)
            let (data, response) = try await session.data(for: urlRequest)
            return (data, response as? HTTPURLResponse)
        }
    }
}

/// Test / offline loader backed by an in-memory map and optional delay.
public actor StubImageDataLoader: ImageDataLoading {
    public var responses: [String: Data]
    public var fetchCount: [String: Int] = [:]
    public var delayNanoseconds: UInt64

    public init(responses: [String: Data] = [:], delayNanoseconds: UInt64 = 0) {
        self.responses = responses
        self.delayNanoseconds = delayNanoseconds
    }

    public func setResponse(_ data: Data, forKey key: String) {
        responses[key] = data
    }

    public func data(for request: ImageRequest) async throws -> (Data, HTTPURLResponse?) {
        if delayNanoseconds > 0 {
            try await Task.sleep(nanoseconds: delayNanoseconds)
        }
        switch request.source {
        case .data(let data):
            return (data, nil)
        case .file(let url):
            let data = try Data(contentsOf: url)
            return (data, nil)
        case .url(let url):
            let key = url.absoluteString
            fetchCount[key, default: 0] += 1
            guard let data = responses[key] else {
                throw ImageError.network("No stub response for \(key)")
            }
            return (data, nil)
        }
    }

    public func fetchCount(for url: String) -> Int {
        fetchCount[url] ?? 0
    }
}
