//
//  UpscaleError.swift
//  AidokuUpscale
//

import Foundation

public enum UpscaleError: Error, Sendable, Hashable {
    case invalidImage(String)
    case modelNotFound(String)
    case modelLoadFailed(String)
    case processingFailed(String)
    case network(String)
    case io(String)
    case unsupported(String)
}

extension UpscaleError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .invalidImage(let message): return "Invalid image: \(message)"
        case .modelNotFound(let message): return "Model not found: \(message)"
        case .modelLoadFailed(let message): return "Failed to load model: \(message)"
        case .processingFailed(let message): return "Upscale failed: \(message)"
        case .network(let message): return "Network error: \(message)"
        case .io(let message): return "I/O error: \(message)"
        case .unsupported(let message): return "Unsupported: \(message)"
        }
    }
}
