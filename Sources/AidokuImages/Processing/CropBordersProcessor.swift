//
//  CropBordersProcessor.swift
//  AidokuImages
//
//  Port of iOS Reader CropBordersProcessor to pure RGBA (no UIKit / Nuke).
//

import Foundation

/// Crops uniform white / black / transparent borders from manga page images.
public struct CropBordersProcessor: ImageProcessor {
    public let whiteThreshold: UInt8
    public let blackThreshold: UInt8
    /// Analysis is performed on a downscaled copy for speed (legacy uses 0.4).
    public let analysisScale: Double

    public var identifier: String {
        "com.github.Aidoku/AidokuImages/cropBorders?w=\(whiteThreshold)&b=\(blackThreshold)&s=\(analysisScale)"
    }

    public init(
        whiteThreshold: UInt8 = 0xAA,
        blackThreshold: UInt8 = 0x05,
        analysisScale: Double = 0.4
    ) {
        self.whiteThreshold = whiteThreshold
        self.blackThreshold = blackThreshold
        self.analysisScale = analysisScale
    }

    public func process(_ image: ImageData) async throws -> ImageData {
        guard image.width > 0, image.height > 0 else { return image }

        let scale = min(1, max(0.05, analysisScale))
        let analysis: ImageData
        if scale < 1 {
            let w = max(1, Int((Double(image.width) * scale).rounded()))
            let h = max(1, Int((Double(image.height) * scale).rounded()))
            analysis = image.resized(width: w, height: h)
        } else {
            analysis = image
        }

        let rect = contentRect(in: analysis, scale: scale)
        guard !rect.isEmpty else { return image }

        // contentRect is already mapped back to full-resolution coordinates.
        let cropped = image.cropped(to: rect)
        return cropped.width > 0 && cropped.height > 0 ? cropped : image
    }

    /// Content bounding box in *full-resolution* pixel coordinates.
    public func contentRect(in image: ImageData, scale: Double = 1) -> PixelRect {
        let height = image.height
        let width = image.width
        guard width > 0, height > 0 else {
            return PixelRect(x: 0, y: 0, width: 0, height: 0)
        }

        var lowX = width
        var lowY = height
        var highX = -1
        var highY = -1

        let white = whiteThreshold
        let black = blackThreshold
        let rgba = image.rgba

        for y in 0..<height {
            let row = y * width * 4
            for x in 0..<width {
                let i = row + x * 4
                let a = rgba[i + 3]
                // crop transparent
                if a == 0 { continue }

                let r = rgba[i]
                let g = rgba[i + 1]
                let b = rgba[i + 2]

                // crop white
                if r > white && g > white && b > white {
                    continue
                }
                // crop black
                if r < black && g < black && b < black {
                    continue
                }

                if x < lowX { lowX = x }
                if x > highX { highX = x }
                if y < lowY { lowY = y }
                if y > highY { highY = y }
            }
        }

        guard highX >= lowX, highY >= lowY else {
            return PixelRect(x: 0, y: 0, width: 0, height: 0)
        }

        let inv = scale > 0 ? (1.0 / scale) : 1.0
        let x = Int((Double(lowX) * inv).rounded(.down))
        let y = Int((Double(lowY) * inv).rounded(.down))
        let w = Int((Double(highX - lowX + 1) * inv).rounded(.up))
        let h = Int((Double(highY - lowY + 1) * inv).rounded(.up))
        return PixelRect(x: x, y: y, width: w, height: h)
    }
}
