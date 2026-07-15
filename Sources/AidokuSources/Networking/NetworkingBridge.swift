//
//  NetworkingBridge.swift
//  AidokuSources
//
//  Bridges AidokuNetworking.NetworkClient into the Sources `NetworkClient` protocol.
//

import AidokuNetworking
import Foundation

/// Adapts `AidokuNetworking.NetworkClient` to `AidokuSources.NetworkClient`.
public struct BridgedNetworkClient: NetworkClient {
    private let client: AidokuNetworking.NetworkClient

    public init(client: AidokuNetworking.NetworkClient) {
        self.client = client
    }

    public func data(for request: NetworkRequest) async throws -> NetworkResponse {
        var net = AidokuNetworking.NetworkRequest(
            url: request.url,
            method: AidokuNetworking.HTTPMethod(rawValue: request.method.rawValue) ?? .get,
            headers: request.headers,
            body: request.body
        )
        if let timeout = request.timeout {
            net.timeout = timeout
        }
        let response = try await client.data(for: net)
        return NetworkResponse(
            data: response.data,
            statusCode: response.statusCode,
            headers: response.headers,
            url: response.url
        )
    }

    public func download(for request: NetworkRequest) async throws -> URL {
        var net = AidokuNetworking.NetworkRequest(
            url: request.url,
            method: AidokuNetworking.HTTPMethod(rawValue: request.method.rawValue) ?? .get,
            headers: request.headers,
            body: request.body
        )
        if let timeout = request.timeout {
            net.timeout = timeout
        }
        let temp = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: false)
        let result = try await client.download(net, to: temp)
        return result.fileURL
    }
}
