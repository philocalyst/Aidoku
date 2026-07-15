//
//  NetworkResponse.swift
//  AidokuNetworking
//

import Foundation

/// Sendable description of an HTTP response.
public struct NetworkResponse: Sendable, Hashable {
    public let data: Data
    public let statusCode: Int
    /// Response header fields as reported by Foundation (keys may be canonicalized).
    public let headers: [String: String]
    /// Final URL after redirects, when available.
    public let url: URL?

    public init(
        data: Data,
        statusCode: Int,
        headers: [String: String] = [:],
        url: URL? = nil
    ) {
        self.data = data
        self.statusCode = statusCode
        self.headers = headers
        self.url = url
    }

    /// `true` when status is in `200..<300`.
    public var isSuccess: Bool {
        (200..<300).contains(statusCode)
    }

    /// UTF-8 body text when decodable.
    public var text: String? {
        String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .ascii)
    }

    /// Case-insensitive header lookup.
    public func value(forHeader name: String) -> String? {
        if let direct = headers[name] { return direct }
        let lower = name.lowercased()
        return headers.first { $0.key.lowercased() == lower }?.value
    }

    /// Decode JSON body as `T` with a fresh decoder (avoids non-`Sendable` decoder traffic).
    public func decode<T: Decodable>(_ type: T.Type = T.self) throws -> T {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw NetworkError.decoding(String(describing: error))
        }
    }

    /// Decode JSON body with a caller-supplied decoder (same isolation only).
    public func decode<T: Decodable>(_ type: T.Type, decoder: JSONDecoder) throws -> T {
        do {
            return try decoder.decode(type, from: data)
        } catch {
            throw NetworkError.decoding(String(describing: error))
        }
    }

    /// Build from Foundation response pair.
    public init(data: Data, urlResponse: URLResponse) {
        if let http = urlResponse as? HTTPURLResponse {
            self.data = data
            self.statusCode = http.statusCode
            self.url = http.url
            var map: [String: String] = [:]
            for (key, value) in http.allHeaderFields {
                if let key = key as? String {
                    map[key] = String(describing: value)
                }
            }
            self.headers = map
        } else {
            self.data = data
            self.statusCode = 200
            self.headers = [:]
            self.url = urlResponse.url
        }
    }
}
