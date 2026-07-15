//
//  PlatformError.swift
//  AidokuPlatform
//

import Foundation

/// Errors raised by platform adapters.
public enum PlatformError: Error, Sendable, Hashable, LocalizedError {
    case cancelled
    case unsupported(String)
    case unavailable(String)
    case authorizationDenied
    case authenticationFailed
    case invalidPIN
    case io(String)
    case notFound(String)
    case oauth(String)
    case webView(String)
    case secureStore(String)

    public var errorDescription: String? {
        switch self {
        case .cancelled:
            return "The operation was cancelled."
        case .unsupported(let detail):
            return "Unsupported on this platform: \(detail)"
        case .unavailable(let detail):
            return "Unavailable: \(detail)"
        case .authorizationDenied:
            return "Authorization was denied."
        case .authenticationFailed:
            return "Authentication failed."
        case .invalidPIN:
            return "Invalid PIN."
        case .io(let detail):
            return "I/O error: \(detail)"
        case .notFound(let detail):
            return "Not found: \(detail)"
        case .oauth(let detail):
            return "OAuth error: \(detail)"
        case .webView(let detail):
            return "WebView error: \(detail)"
        case .secureStore(let detail):
            return "Secure store error: \(detail)"
        }
    }
}
