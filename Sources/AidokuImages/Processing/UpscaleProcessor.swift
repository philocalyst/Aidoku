//
//  UpscaleProcessor.swift
//  AidokuImages
//
//  Protocol hook replacing Nuke UpscaleProcessor (no Vision / UIKit dep).
//

import Foundation

/// External upscaling model (CoreML / ONNX / etc.) plugged in by the app layer.
public protocol UpscaleHandler: Sendable {
    /// Max source height this handler will upscale; taller images pass through.
    var maxSourceHeight: Int { get }
    /// Whether an upscaling model is currently enabled.
    var isEnabled: Bool { get }
    func upscale(_ image: ImageData) async throws -> ImageData
}

extension UpscaleHandler {
    public var maxSourceHeight: Int { 2000 }
    public var isEnabled: Bool { true }
}

/// Processor that delegates to an `UpscaleHandler` when enabled and under height cap.
public struct UpscaleProcessor: ImageProcessor {
    public let handler: any UpscaleHandler

    public var identifier: String {
        "com.github.Aidoku/AidokuImages/upscale?maxH=\(handler.maxSourceHeight)"
    }

    public init(handler: any UpscaleHandler) {
        self.handler = handler
    }

    public func process(_ image: ImageData) async throws -> ImageData {
        guard handler.isEnabled else { return image }
        guard image.height < handler.maxSourceHeight else { return image }
        return try await handler.upscale(image)
    }
}

/// No-op / test double that doubles dimensions via nearest-neighbor.
public struct NearestNeighbor2xUpscaleHandler: UpscaleHandler {
    public var maxSourceHeight: Int
    public var isEnabled: Bool

    public init(maxSourceHeight: Int = 10_000, isEnabled: Bool = true) {
        self.maxSourceHeight = maxSourceHeight
        self.isEnabled = isEnabled
    }

    public func upscale(_ image: ImageData) async throws -> ImageData {
        image.resized(width: image.width * 2, height: image.height * 2)
    }
}
