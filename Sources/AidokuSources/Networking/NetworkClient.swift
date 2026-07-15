//
//  NetworkClient.swift
//  AidokuSources
//
//  Abstract networking for hosts and builtin runners.
//  MERGE: Prefer AidokuNetworking.NetworkClient once that package lands.
//

import AidokuDomain
import Foundation

public struct NetworkRequest: Sendable, Hashable {
    public var url: URL
    public var method: HTTPMethod
    public var headers: [String: String]
    public var body: Data?
    public var timeout: TimeInterval?

    public init(
        url: URL,
        method: HTTPMethod = .get,
        headers: [String: String] = [:],
        body: Data? = nil,
        timeout: TimeInterval? = nil
    ) {
        self.url = url
        self.method = method
        self.headers = headers
        self.body = body
        self.timeout = timeout
    }

    public func asURLRequest() -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method.rawValue
        for (key, value) in headers {
            request.setValue(value, forHTTPHeaderField: key)
        }
        request.httpBody = body
        if let timeout {
            request.timeoutInterval = timeout
        }
        return request
    }
}

public struct NetworkResponse: Sendable {
    public var data: Data
    public var statusCode: Int
    public var headers: [String: String]
    public var url: URL?

    public init(data: Data, statusCode: Int, headers: [String: String] = [:], url: URL? = nil) {
        self.data = data
        self.statusCode = statusCode
        self.headers = headers
        self.url = url
    }

    public init(data: Data, response: URLResponse) {
        self.data = data
        let http = response as? HTTPURLResponse
        self.statusCode = http?.statusCode ?? 200
        var mapped: [String: String] = [:]
        if let fields = http?.allHeaderFields {
            for (key, value) in fields {
                if let k = key as? String {
                    mapped[k] = "\(value)"
                }
            }
        }
        self.headers = mapped
        self.url = response.url
    }
}

public protocol NetworkClient: Sendable {
    func data(for request: NetworkRequest) async throws -> NetworkResponse
    func download(for request: NetworkRequest) async throws -> URL
}

public extension NetworkClient {
    func data(for url: URL, method: HTTPMethod = .get, headers: [String: String] = [:], body: Data? = nil) async throws -> NetworkResponse {
        try await data(for: NetworkRequest(url: url, method: method, headers: headers, body: body))
    }

    func object<T: Decodable>(
        _ type: T.Type = T.self,
        from request: NetworkRequest,
        decoder: JSONDecoder = JSONDecoder()
    ) async throws -> T {
        let response = try await data(for: request)
        return try decoder.decode(T.self, from: response.data)
    }
}

/// Default Foundation-backed client. Does not pin TLS; inject a custom client for that.
public struct URLSessionNetworkClient: NetworkClient {
    public let session: URLSession
    public let defaultTimeout: TimeInterval

    public init(session: URLSession = .shared, defaultTimeout: TimeInterval = 60) {
        self.session = session
        self.defaultTimeout = defaultTimeout
    }

    public func data(for request: NetworkRequest) async throws -> NetworkResponse {
        var urlRequest = request.asURLRequest()
        if request.timeout == nil {
            urlRequest.timeoutInterval = defaultTimeout
        }
        let (data, response) = try await session.data(for: urlRequest)
        return NetworkResponse(data: data, response: response)
    }

    public func download(for request: NetworkRequest) async throws -> URL {
        var urlRequest = request.asURLRequest()
        if request.timeout == nil {
            urlRequest.timeoutInterval = defaultTimeout
        }
        let (tempURL, _) = try await session.download(for: urlRequest)
        let destination = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension(tempURL.pathExtension)
        try? FileManager.default.removeItem(at: destination)
        try FileManager.default.moveItem(at: tempURL, to: destination)
        return destination
    }
}

/// In-memory client for tests. Actor isolation protects the handler map (no locks in async).
public actor MockNetworkClient: NetworkClient {
    private var handlers: [String: NetworkResponse] = [:]
    private var fallback: NetworkResponse?

    public init() {}

    public func setHandler(for urlPrefix: String, response: NetworkResponse) {
        handlers[urlPrefix] = response
    }

    public func setFallback(_ response: NetworkResponse) {
        fallback = response
    }

    public func data(for request: NetworkRequest) async throws -> NetworkResponse {
        let absolute = request.url.absoluteString
        for (prefix, response) in handlers where absolute.hasPrefix(prefix) {
            return response
        }
        if let fallback { return fallback }
        throw AidokuError.network("No mock handler for \(absolute)")
    }

    public func download(for request: NetworkRequest) async throws -> URL {
        let response = try await data(for: request)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try response.data.write(to: url)
        return url
    }
}
