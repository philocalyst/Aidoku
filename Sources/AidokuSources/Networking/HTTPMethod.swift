//
//  HTTPMethod.swift
//  AidokuSources
//

import Foundation

public enum HTTPMethod: String, Codable, Sendable, Hashable, CaseIterable {
    case get = "GET"
    case post = "POST"
    case head = "HEAD"
    case put = "PUT"
    case delete = "DELETE"
    case patch = "PATCH"
    case options = "OPTIONS"
    case connect = "CONNECT"
    case trace = "TRACE"

    /// Legacy wasm host integer encoding.
    public init(wasmRawValue: Int) {
        switch wasmRawValue {
        case 0: self = .get
        case 1: self = .post
        case 2: self = .head
        case 3: self = .put
        case 4: self = .delete
        case 5: self = .patch
        case 6: self = .options
        case 7: self = .connect
        case 8: self = .trace
        default: self = .get
        }
    }

    public var wasmRawValue: Int {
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
}
