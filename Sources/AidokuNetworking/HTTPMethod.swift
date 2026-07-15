//
//  HTTPMethod.swift
//  AidokuNetworking
//

import Foundation

/// HTTP request method.
public enum HTTPMethod: String, Sendable, Hashable, Codable, CaseIterable {
    case get = "GET"
    case post = "POST"
    case put = "PUT"
    case patch = "PATCH"
    case delete = "DELETE"
    case head = "HEAD"
    case options = "OPTIONS"
    case connect = "CONNECT"
    case trace = "TRACE"

    /// Integer raw values matching legacy Wasm `HttpMethod` for migration.
    public var wasmValue: Int {
        switch self {
        case .get: 0
        case .post: 1
        case .head: 2
        case .put: 3
        case .delete: 4
        case .patch: 5
        case .options: 6
        case .connect: 7
        case .trace: 8
        }
    }

    public init?(wasmValue: Int) {
        switch wasmValue {
        case 0: self = .get
        case 1: self = .post
        case 2: self = .head
        case 3: self = .put
        case 4: self = .delete
        case 5: self = .patch
        case 6: self = .options
        case 7: self = .connect
        case 8: self = .trace
        default: return nil
        }
    }
}
