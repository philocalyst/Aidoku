//
//  DownsampleProcessor.swift
//  AidokuImages
//
//  Ports Shared/Utilities/DownsampleProcessor math without UIKit / Nuke.
//

import Foundation

/// Pure downsample geometry helpers (unit-tested).
public enum DownsampleMath: Sendable {
    /// Uniform scale that fits `source` into `target` without upscaling.
    /// Returns `1` when no shrink is needed, or a value in `(0, 1)`.
    public static func scale(
        sourceWidth: Double,
        sourceHeight: Double,
        targetWidth: Double,
        targetHeight: Double
    ) -> Double {
        guard sourceWidth > 0, sourceHeight > 0 else { return 1 }
        let scaleHor = targetWidth / sourceWidth
        let scaleVert = targetHeight / sourceHeight
        let scale = min(scaleHor, scaleVert)
        if scale >= 1 { return 1 }
        return scale
    }

    /// Final integer size after downsample (rounded). `nil` if no change.
    public static func finalSize(
        sourceWidth: Int,
        sourceHeight: Int,
        targetWidth: Double,
        targetHeight: Double
    ) -> (width: Int, height: Int)? {
        let scale = scale(
            sourceWidth: Double(sourceWidth),
            sourceHeight: Double(sourceHeight),
            targetWidth: targetWidth,
            targetHeight: targetHeight
        )
        if scale >= 1 { return nil }
        let w = Int((Double(sourceWidth) * scale).rounded())
        let h = Int((Double(sourceHeight) * scale).rounded())
        guard w > 0, h > 0 else { return nil }
        if w == sourceWidth && h == sourceHeight { return nil }
        return (w, h)
    }

    /// Max pixel size used by ImageIO-style thumbnail decode (legacy parity).
    public static func maxPixelSize(
        sourceWidth: Int,
        sourceHeight: Int,
        targetWidth: Double,
        targetHeight: Double,
        scaleFactor: Double = 1
    ) -> Double? {
        guard let size = finalSize(
            sourceWidth: sourceWidth,
            sourceHeight: sourceHeight,
            targetWidth: targetWidth,
            targetHeight: targetHeight
        ) else { return nil }
        return (Double(max(size.width, size.height)) * scaleFactor).rounded()
    }
}

/// Downsample processor — never upscales; shrinks to fit target box.
public struct DownsampleProcessor: ImageProcessor {
    public let targetWidth: Double
    public let targetHeight: Double
    public let scaleFactor: Double

    public var identifier: String {
        "com.github.Aidoku/AidokuImages/downsample?w=\(targetWidth)&h=\(targetHeight)&s=\(scaleFactor)"
    }

    public init(width: Double, height: Double = .infinity, scaleFactor: Double = 1) {
        self.targetWidth = width
        self.targetHeight = height
        self.scaleFactor = scaleFactor
    }

    public init(sizeWidth: Double, sizeHeight: Double, scaleFactor: Double = 1) {
        self.targetWidth = sizeWidth
        self.targetHeight = sizeHeight
        self.scaleFactor = scaleFactor
    }

    public func process(_ image: ImageData) async throws -> ImageData {
        guard let size = DownsampleMath.finalSize(
            sourceWidth: image.width,
            sourceHeight: image.height,
            targetWidth: targetWidth,
            targetHeight: targetHeight
        ) else {
            return image
        }
        return image.resized(width: size.width, height: size.height)
    }
}
