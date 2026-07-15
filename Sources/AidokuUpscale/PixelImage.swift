//
//  PixelImage.swift
//  AidokuUpscale
//
//  Platform-agnostic RGBA image buffer (no UIKit/AppKit/CG dependency).
//

import Foundation

/// Contiguous 8-bit RGBA pixel buffer (`bytesPerPixel == 4`).
public struct PixelImage: Sendable, Hashable {
    public let width: Int
    public let height: Int
    /// Row stride in bytes. Defaults to `width * 4`.
    public let bytesPerRow: Int
    /// Packed RGBA samples (`R, G, B, A` per pixel).
    public let rgba: [UInt8]

    public static let bytesPerPixel = 4

    public init(width: Int, height: Int, bytesPerRow: Int? = nil, rgba: [UInt8]) throws {
        guard width > 0, height > 0 else {
            throw UpscaleError.invalidImage("width and height must be positive")
        }
        let stride = bytesPerRow ?? width * Self.bytesPerPixel
        guard stride >= width * Self.bytesPerPixel else {
            throw UpscaleError.invalidImage("bytesPerRow too small for width")
        }
        let expected = stride * height
        guard rgba.count >= expected else {
            throw UpscaleError.invalidImage(
                "RGBA buffer length \(rgba.count) < expected \(expected)"
            )
        }
        self.width = width
        self.height = height
        self.bytesPerRow = stride
        // Keep only the used span so callers can pass oversized buffers safely.
        self.rgba = Array(rgba.prefix(expected))
    }

    /// Convenience for tightly packed buffers (`bytesPerRow == width * 4`).
    public static func packed(width: Int, height: Int, rgba: [UInt8]) throws -> PixelImage {
        try PixelImage(width: width, height: height, bytesPerRow: width * bytesPerPixel, rgba: rgba)
    }

    public var pixelCount: Int { width * height }

    /// Sample RGBA at pixel coordinates (origin top-left).
    public func pixel(x: Int, y: Int) -> (r: UInt8, g: UInt8, b: UInt8, a: UInt8) {
        let offset = y * bytesPerRow + x * Self.bytesPerPixel
        return (rgba[offset], rgba[offset + 1], rgba[offset + 2], rgba[offset + 3])
    }
}
