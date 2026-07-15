//
//  NullUpscaleEngine.swift
//  AidokuUpscale
//
//  No-op engine used when upscaling is disabled or CoreML is unavailable.
//

/// Identity upscale engine — returns the input buffer unchanged.
///
/// Safe on every platform; requires no Metal, CoreML, or model files.
public struct NullUpscaleEngine: UpscaleEngine {
    public init() {}

    public func process(_ image: PixelImage) async throws -> PixelImage {
        image
    }
}
