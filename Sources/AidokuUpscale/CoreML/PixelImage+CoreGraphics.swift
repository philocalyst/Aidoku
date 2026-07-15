//
//  PixelImage+CoreGraphics.swift
//  AidokuUpscale
//
//  Bridging helpers used by CoreML engines (Apple platforms).
//

#if canImport(CoreGraphics)
import CoreGraphics
import Foundation

extension PixelImage {
    /// Build a `CGImage` with premultiplied-last RGBA.
    public func makeCGImage() -> CGImage? {
        var pixels = rgba
        let count = pixels.count
        guard
            let data = CFDataCreate(nil, &pixels, count),
            let provider = CGDataProvider(data: data)
        else {
            return nil
        }
        let bitmapInfo = CGBitmapInfo.byteOrder32Big.rawValue
            | CGImageAlphaInfo.premultipliedLast.rawValue
        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 8 * Self.bytesPerPixel,
            bytesPerRow: bytesPerRow,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: bitmapInfo),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }

    /// Create a `PixelImage` from a `CGImage` (converted to RGBA).
    public static func from(cgImage: CGImage) throws -> PixelImage {
        let width = cgImage.width
        let height = cgImage.height
        let bytesPerRow = width * bytesPerPixel
        var buffer = [UInt8](repeating: 0, count: bytesPerRow * height)

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
        guard let context = CGContext(
            data: &buffer,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            throw UpscaleError.processingFailed("Unable to create CGContext for PixelImage conversion")
        }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        return try PixelImage(width: width, height: height, bytesPerRow: bytesPerRow, rgba: buffer)
    }
}
#endif
