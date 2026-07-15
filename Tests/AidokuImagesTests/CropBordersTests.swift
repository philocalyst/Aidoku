//
//  CropBordersTests.swift
//  AidokuImagesTests
//

import AidokuImages
import XCTest

final class CropBordersTests: XCTestCase {
    func testCropsWhiteBorder() async throws {
        // 10x10 white with 4x4 black content at (3,3)
        var rgba = [UInt8](repeating: 255, count: 10 * 10 * 4)
        for y in 3..<7 {
            for x in 3..<7 {
                let i = (y * 10 + x) * 4
                rgba[i] = 20
                rgba[i + 1] = 20
                rgba[i + 2] = 20
                rgba[i + 3] = 255
            }
        }
        let image = ImageData(width: 10, height: 10, rgba: rgba)
        let processor = CropBordersProcessor(analysisScale: 1)
        let out = try await processor.process(image)
        XCTAssertEqual(out.width, 4)
        XCTAssertEqual(out.height, 4)
        XCTAssertEqual(out.pixel(x: 0, y: 0).r, 20)
    }

    func testCropsBlackBorder() async throws {
        // 8x8 black with 2x2 gray content at (2,2)
        var rgba = [UInt8](repeating: 0, count: 8 * 8 * 4)
        for i in stride(from: 3, to: rgba.count, by: 4) {
            rgba[i] = 255 // opaque black
        }
        for y in 2..<4 {
            for x in 2..<4 {
                let i = (y * 8 + x) * 4
                rgba[i] = 128
                rgba[i + 1] = 128
                rgba[i + 2] = 128
                rgba[i + 3] = 255
            }
        }
        let image = ImageData(width: 8, height: 8, rgba: rgba)
        let out = try await CropBordersProcessor(analysisScale: 1).process(image)
        XCTAssertEqual(out.width, 2)
        XCTAssertEqual(out.height, 2)
    }

    func testNoContentReturnsOriginal() async throws {
        let image = ImageData(width: 5, height: 5, color: .white)
        let out = try await CropBordersProcessor(analysisScale: 1).process(image)
        XCTAssertEqual(out, image)
    }

    func testContentRectMath() {
        var rgba = [UInt8](repeating: 255, count: 6 * 6 * 4)
        // content pixel at (1,2)
        let i = (2 * 6 + 1) * 4
        rgba[i] = 0
        rgba[i + 1] = 0
        rgba[i + 2] = 0
        rgba[i + 3] = 255
        // wait — pure black is cropped. Use mid gray.
        rgba[i] = 100
        rgba[i + 1] = 100
        rgba[i + 2] = 100

        let image = ImageData(width: 6, height: 6, rgba: rgba)
        let rect = CropBordersProcessor(analysisScale: 1).contentRect(in: image, scale: 1)
        XCTAssertEqual(rect.x, 1)
        XCTAssertEqual(rect.y, 2)
        XCTAssertEqual(rect.width, 1)
        XCTAssertEqual(rect.height, 1)
    }
}
