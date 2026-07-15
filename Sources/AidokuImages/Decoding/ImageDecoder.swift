//
//  ImageDecoder.swift
//  AidokuImages
//
//  Decodes PNG / JPEG / WebP (via ImageFormats when linked) and GIF first-frame.
//

import Foundation

#if canImport(ImageFormats)
import ImageFormats
#endif

public enum ImageDecoder: Sendable {
    /// Decode a still image. GIF returns the first frame only.
    public static func decode(_ data: Data) throws -> ImageData {
        guard !data.isEmpty else { throw ImageError.emptyData }
        // Pure-Foundation test pattern always wins (unit tests / offline stubs).
        if let test = decodeTestPattern(data) {
            return test
        }
        let format = ImageFormat.detect(from: data)
        return try decode(data, format: format)
    }

    public static func decode(_ data: Data, format: ImageFormat?) throws -> ImageData {
        guard !data.isEmpty else { throw ImageError.emptyData }
        if let test = decodeTestPattern(data) {
            return test
        }

        let resolved = format ?? ImageFormat.detect(from: data)
        switch resolved {
        case .gif:
            return try GIFDecoder.decodeFirstFrame(data)
        case .png, .jpeg, .webp:
            return try decodeStill(data, format: resolved!)
        case nil:
            // Attempt still decode without known format.
            return try decodeStill(data, format: nil)
        }
    }

    /// Decode still formats only (no GIF animation path).
    public static func decodeStill(_ data: Data, format: ImageFormat?) throws -> ImageData {
        #if canImport(ImageFormats)
        do {
            let bytes = [UInt8](data)
            let image: ImageFormats.Image<RGBA>
            if let format {
                switch format {
                case .png:
                    image = try ImageFormats.Image<RGBA>.load(from: bytes, as: .png)
                case .jpeg:
                    image = try ImageFormats.Image<RGBA>.load(from: bytes, as: .jpeg)
                case .webp:
                    image = try ImageFormats.Image<RGBA>.load(from: bytes, as: .webp)
                case .gif:
                    throw ImageError.unsupportedFormat("gif")
                }
            } else {
                image = try ImageFormats.Image<RGBA>.load(from: bytes)
            }
            return ImageData(image)
        } catch let error as ImageError {
            throw error
        } catch {
            throw ImageError.decodeFailed(String(describing: error))
        }
        #else
        // Foundation-only stub path — produce a documented placeholder decode failure
        // unless the payload is our tiny test-pattern format (see `encodeTestPattern`).
        if let test = decodeTestPattern(data) {
            return test
        }
        let name = format?.rawValue ?? "unknown"
        throw ImageError.decodeFailed(
            "ImageFormats unavailable; cannot decode \(name). Link ImageFormats or use test pattern."
        )
        #endif
    }

    // MARK: - Test pattern (pure Foundation, no ImageFormats)

    /// Magic for a minimal RGBA dump used by unit tests when ImageFormats is absent:
    /// `"AIDOKUIMG" (8) + width UInt32 BE + height UInt32 BE + rgba bytes`.
    public static let testPatternMagic = Data("AIDOKUIMG".utf8)

    public static func encodeTestPattern(_ image: ImageData) -> Data {
        var data = Data()
        data.append(testPatternMagic)
        var w = UInt32(image.width).bigEndian
        var h = UInt32(image.height).bigEndian
        withUnsafeBytes(of: &w) { data.append(contentsOf: $0) }
        withUnsafeBytes(of: &h) { data.append(contentsOf: $0) }
        data.append(contentsOf: image.rgba)
        return data
    }

    public static func decodeTestPattern(_ data: Data) -> ImageData? {
        guard data.starts(with: testPatternMagic), data.count >= 16 else { return nil }
        let w = readUInt32BE(data, at: 8)
        let h = readUInt32BE(data, at: 12)
        let expected = Int(w) * Int(h) * 4
        guard expected >= 0, data.count >= 16 + expected else { return nil }
        let rgba = Array(data[16..<(16 + expected)])
        return ImageData(width: Int(w), height: Int(h), rgba: rgba)
    }

    private static func readUInt32BE(_ data: Data, at offset: Int) -> UInt32 {
        UInt32(data[offset]) << 24
            | UInt32(data[offset + 1]) << 16
            | UInt32(data[offset + 2]) << 8
            | UInt32(data[offset + 3])
    }
}
