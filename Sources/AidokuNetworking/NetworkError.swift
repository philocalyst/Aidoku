//
//  NetworkError.swift
//  AidokuNetworking
//

import Foundation

/// Errors produced by `AidokuNetworking`.
public enum NetworkError: Error, Sendable, Equatable {
    case invalidURL(String)
    case noData
    case transport(String)
    case http(statusCode: Int)
    case decoding(String)
    case rateLimited
    case challengeFailed(kind: String, reason: String)
    case cancelled
    case downloadFailed(String)
    case maxRetriesExceeded(statusCode: Int?)
    case challengeRequired(kind: String)
}

extension NetworkError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .invalidURL(let value):
            "Invalid URL: \(value)"
        case .noData:
            "Response contained no data"
        case .transport(let message):
            "Transport error: \(message)"
        case .http(let statusCode):
            "HTTP error \(statusCode)"
        case .decoding(let message):
            "Decoding error: \(message)"
        case .rateLimited:
            "Rate limited"
        case .challengeFailed(let kind, let reason):
            "Challenge failed (\(kind)): \(reason)"
        case .cancelled:
            "Request cancelled"
        case .downloadFailed(let message):
            "Download failed: \(message)"
        case .maxRetriesExceeded(let statusCode):
            if let statusCode {
                "Max retries exceeded (last status \(statusCode))"
            } else {
                "Max retries exceeded"
            }
        case .challengeRequired(let kind):
            "Challenge required: \(kind)"
        }
    }
}
