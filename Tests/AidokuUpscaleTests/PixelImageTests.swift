//
//  PixelImageTests.swift
//  AidokuUpscaleTests
//

import AidokuUpscale
import XCTest

final class PixelImageTests: XCTestCase {
    func testRejectsEmptyDimensions() {
        XCTAssertThrowsError(try PixelImage.packed(width: 0, height: 1, rgba: []))
        XCTAssertThrowsError(try PixelImage.packed(width: 1, height: 0, rgba: []))
    }

    func testRejectsShortBuffer() {
        XCTAssertThrowsError(
            try PixelImage.packed(width: 2, height: 2, rgba: [0, 0, 0, 0])
        )
    }

    func testAcceptsTightlyPackedBuffer() throws {
        let rgba = [UInt8](repeating: 255, count: 4 * 3 * 2)
        let image = try PixelImage.packed(width: 3, height: 2, rgba: rgba)
        XCTAssertEqual(image.pixelCount, 6)
        XCTAssertEqual(image.bytesPerRow, 12)
    }

    func testCustomBytesPerRow() throws {
        // 2px wide with padding to 16-byte rows
        var rgba = [UInt8](repeating: 0, count: 16 * 2)
        rgba[0] = 1
        rgba[1] = 2
        rgba[2] = 3
        rgba[3] = 4
        let image = try PixelImage(width: 2, height: 2, bytesPerRow: 16, rgba: rgba)
        XCTAssertEqual(image.bytesPerRow, 16)
        let p = image.pixel(x: 0, y: 0)
        XCTAssertEqual(p.r, 1)
    }
}
