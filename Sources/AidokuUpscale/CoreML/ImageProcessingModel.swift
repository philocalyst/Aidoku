//
//  ImageProcessingModel.swift
//  AidokuUpscale
//
//  CoreML-backed image processors (Apple platforms only).
//

#if canImport(CoreML)
import CoreML
import Foundation

/// Loads from an `MLModel` + config dictionary and processes `PixelImage`s.
public protocol ImageProcessingModel: Sendable {
    init?(model: MLModel, config: [String: Any])
    func process(_ image: PixelImage) async throws -> PixelImage
}
#endif
