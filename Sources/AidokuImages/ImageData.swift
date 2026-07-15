//
//  ImageData.swift
//  AidokuImages
//
//  Platform-agnostic RGBA image buffer. No UIKit / AppKit types.
//

import Foundation

#if canImport(ImageFormats)
import ImageFormats
#endif

/// Sendable RGBA pixel buffer (`width * height * 4` bytes, row-major, non-premultiplied).
public struct ImageData: Sendable, Hashable {
    public let width: Int
    public let height: Int
    /// Packed RGBA8 samples. Count is always `width * height * 4`.
    public let rgba: [UInt8]

    /// Approximate memory cost used by `MemoryCache` eviction.
    public var cost: Int {
        rgba.count + MemoryLayout<ImageData>.size
    }

    public var pixelCount: Int {
        width * height
    }

    public init(width: Int, height: Int, rgba: [UInt8]) {
        precondition(width >= 0 && height >= 0, "negative dimensions")
        precondition(
            rgba.count == width * height * 4,
            "rgba byte count must equal width * height * 4"
        )
        self.width = width
        self.height = height
        self.rgba = rgba
    }

    /// Creates a solid-color image.
    public init(width: Int, height: Int, color: RGBAColor) {
        precondition(width >= 0 && height >= 0, "negative dimensions")
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        for i in stride(from: 0, to: bytes.count, by: 4) {
            bytes[i] = color.r
            bytes[i + 1] = color.g
            bytes[i + 2] = color.b
            bytes[i + 3] = color.a
        }
        self.width = width
        self.height = height
        self.rgba = bytes
    }

    /// Sample a single pixel. Out-of-bounds returns transparent black.
    public func pixel(x: Int, y: Int) -> RGBAColor {
        guard x >= 0, y >= 0, x < width, y < height else {
            return .clear
        }
        let i = (y * width + x) * 4
        return RGBAColor(r: rgba[i], g: rgba[i + 1], b: rgba[i + 2], a: rgba[i + 3])
    }

    /// Crop to an integer pixel rect clamped to image bounds.
    public func cropped(to rect: PixelRect) -> ImageData {
        let x0 = max(0, rect.x)
        let y0 = max(0, rect.y)
        let x1 = min(width, rect.x + rect.width)
        let y1 = min(height, rect.y + rect.height)
        let w = max(0, x1 - x0)
        let h = max(0, y1 - y0)
        guard w > 0, h > 0 else {
            return ImageData(width: 0, height: 0, rgba: [])
        }
        var out = [UInt8](repeating: 0, count: w * h * 4)
        for row in 0..<h {
            let srcStart = ((y0 + row) * width + x0) * 4
            let dstStart = row * w * 4
            out[dstStart..<(dstStart + w * 4)] = rgba[srcStart..<(srcStart + w * 4)]
        }
        return ImageData(width: w, height: h, rgba: out)
    }

    /// Nearest-neighbor resize used by downsample / crop preview paths.
    public func resized(width newWidth: Int, height newHeight: Int) -> ImageData {
        guard newWidth > 0, newHeight > 0, width > 0, height > 0 else {
            return ImageData(width: max(0, newWidth), height: max(0, newHeight), rgba: [UInt8](repeating: 0, count: max(0, newWidth) * max(0, newHeight) * 4))
        }
        if newWidth == width && newHeight == height {
            return self
        }
        var out = [UInt8](repeating: 0, count: newWidth * newHeight * 4)
        for y in 0..<newHeight {
            let srcY = min(height - 1, y * height / newHeight)
            for x in 0..<newWidth {
                let srcX = min(width - 1, x * width / newWidth)
                let si = (srcY * width + srcX) * 4
                let di = (y * newWidth + x) * 4
                out[di] = rgba[si]
                out[di + 1] = rgba[si + 1]
                out[di + 2] = rgba[si + 2]
                out[di + 3] = rgba[si + 3]
            }
        }
        return ImageData(width: newWidth, height: newHeight, rgba: out)
    }

    #if canImport(ImageFormats)
    /// Bridge to SwiftCrossUI / ImageFormats RGBA image.
    public func asImageFormatsImage() -> ImageFormats.Image<RGBA> {
        ImageFormats.Image(width: width, height: height, bytes: rgba)
    }

    public init(_ image: ImageFormats.Image<RGBA>) {
        self.width = image.width
        self.height = image.height
        self.rgba = image.bytes
    }
    #endif
}

/// Single RGBA sample.
public struct RGBAColor: Sendable, Hashable, Codable {
    public var r: UInt8
    public var g: UInt8
    public var b: UInt8
    public var a: UInt8

    public init(r: UInt8, g: UInt8, b: UInt8, a: UInt8 = 255) {
        self.r = r
        self.g = g
        self.b = b
        self.a = a
    }

    public static let clear = RGBAColor(r: 0, g: 0, b: 0, a: 0)
    public static let white = RGBAColor(r: 255, g: 255, b: 255, a: 255)
    public static let black = RGBAColor(r: 0, g: 0, b: 0, a: 255)
}

/// Integer pixel rectangle.
public struct PixelRect: Sendable, Hashable, Codable {
    public var x: Int
    public var y: Int
    public var width: Int
    public var height: Int

    public init(x: Int, y: Int, width: Int, height: Int) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public var isEmpty: Bool {
        width <= 0 || height <= 0
    }
}
