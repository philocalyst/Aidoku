//
//  ImageModel.swift
//  AidokuUpscale
//
//  Vision / CoreML image-to-image models (ported from Shared/Upscaling/ImageModel).
//

#if canImport(CoreML) && canImport(Vision) && canImport(CoreImage) && canImport(CoreGraphics)
import CoreGraphics
import CoreImage
import CoreML
import Foundation
import Vision

/// Wrapper for CoreML models that emit a pixel-buffer observation via Vision.
public final class ImageModel: ImageProcessingModel, @unchecked Sendable {
    private let model: MLModel

    public required init?(model: MLModel, config: [String: Any]) {
        self.model = model
    }

    public func process(_ image: PixelImage) async throws -> PixelImage {
        guard let cgImage = image.makeCGImage() else {
            throw UpscaleError.invalidImage("Unable to create CGImage from PixelImage")
        }
        guard let vnModel = try? VNCoreMLModel(for: model) else {
            throw UpscaleError.modelLoadFailed("VNCoreMLModel creation failed")
        }

        let request = VNCoreMLRequest(model: vnModel)
        request.imageCropAndScaleOption = .scaleFill
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        try handler.perform([request])

        guard let result = request.results?.first as? VNPixelBufferObservation else {
            throw UpscaleError.processingFailed("Vision model did not return a pixel buffer")
        }

        let ciImage = CIImage(cvImageBuffer: result.pixelBuffer)
        let context = CIContext(options: nil)
        guard let output = context.createCGImage(ciImage, from: ciImage.extent) else {
            throw UpscaleError.processingFailed("Failed to materialize CIImage output")
        }
        return try PixelImage.from(cgImage: output)
    }
}
#endif
