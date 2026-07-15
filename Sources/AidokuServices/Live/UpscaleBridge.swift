//
//  UpscaleBridge.swift
//  AidokuServices
//
//  Bridges AidokuUpscale.UpscaleEngine into AidokuImages.UpscaleHandler.
//

import AidokuImages
import AidokuUpscale
import Foundation

/// Adapts an `UpscaleEngine` to the image pipeline's `UpscaleHandler` protocol.
public struct UpscaleEngineHandler: UpscaleHandler {
    public let engine: any UpscaleEngine
    public var maxSourceHeight: Int
    public var isEnabled: Bool

    public init(
        engine: any UpscaleEngine,
        maxSourceHeight: Int = 2_000,
        isEnabled: Bool = true
    ) {
        self.engine = engine
        self.maxSourceHeight = maxSourceHeight
        self.isEnabled = isEnabled
    }

    public func upscale(_ image: AidokuImages.ImageData) async throws -> AidokuImages.ImageData {
        let pixel = try AidokuUpscale.PixelImage(width: image.width, height: image.height, rgba: image.rgba)
        let result = try await engine.process(pixel)
        return AidokuImages.ImageData(width: result.width, height: result.height, rgba: result.rgba)
    }
}
