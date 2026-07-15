//
//  UpscaleEngine.swift
//  AidokuUpscale
//
//  Async image upscale pipeline — RGBA in, RGBA out. No Metal requirement.
//

/// Processes a platform-agnostic pixel buffer and returns an (optionally larger) buffer.
public protocol UpscaleEngine: Sendable {
    /// Upscale (or pass-through) `image`. Implementations must not block the cooperative pool.
    func process(_ image: PixelImage) async throws -> PixelImage
}
