//
//  ImageFormat.swift
//  AidokuImages
//

import Foundation

public enum ImageFormat: String, Sendable, Hashable, CaseIterable {
    case png
    case jpeg
    case webp
    case gif

    public init?(fileExtension: String) {
        switch fileExtension.lowercased() {
        case "png": self = .png
        case "jpg", "jpeg", "jpe": self = .jpeg
        case "webp": self = .webp
        case "gif": self = .gif
        default: return nil
        }
    }

    /// Detect format from magic bytes.
    public static func detect(from data: Data) -> ImageFormat? {
        guard data.count >= 12 else {
            // Still try shorter signatures.
            if data.count >= 8, data.starts(with: Self.pngMagic) { return .png }
            if data.count >= 3, data[0] == 0xFF, data[1] == 0xD8, data[2] == 0xFF { return .jpeg }
            if data.count >= 6, data.starts(with: Self.gif87a) || data.starts(with: Self.gif89a) {
                return .gif
            }
            return nil
        }

        if data.starts(with: pngMagic) { return .png }
        if data[0] == 0xFF, data[1] == 0xD8, data[2] == 0xFF { return .jpeg }
        // RIFF....WEBP
        if data[0] == 0x52, data[1] == 0x49, data[2] == 0x46, data[3] == 0x46,
           data[8] == 0x57, data[9] == 0x45, data[10] == 0x42, data[11] == 0x50
        {
            return .webp
        }
        if data.starts(with: gif87a) || data.starts(with: gif89a) { return .gif }
        return nil
    }

    private static let pngMagic: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]
    private static let gif87a: [UInt8] = [0x47, 0x49, 0x46, 0x38, 0x37, 0x61]
    private static let gif89a: [UInt8] = [0x47, 0x49, 0x46, 0x38, 0x39, 0x61]
}
