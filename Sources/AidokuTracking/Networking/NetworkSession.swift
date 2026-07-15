//
//  NetworkSession.swift
//  AidokuTracking
//

import Foundation

/// Injectable HTTP transport. Production uses `URLSessionNetworkSession`.
public protocol NetworkSession: Sendable {
    func data(for request: URLRequest) async throws -> (Data, URLResponse)
}

public struct URLSessionNetworkSession: NetworkSession {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await session.data(for: request)
    }
}

extension NetworkSession {
    public func object<T: Decodable>(
        from request: URLRequest,
        decoder: JSONDecoder = JSONDecoder()
    ) async throws -> T {
        let (data, _) = try await data(for: request)
        return try decoder.decode(T.self, from: data)
    }

    public func object<T: Decodable>(
        from url: URL,
        decoder: JSONDecoder = JSONDecoder()
    ) async throws -> T {
        try await object(from: URLRequest(url: url), decoder: decoder)
    }
}
