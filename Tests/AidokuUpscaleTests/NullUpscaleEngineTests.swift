//
//  NullUpscaleEngineTests.swift
//  AidokuUpscaleTests
//

import AidokuUpscale
import XCTest

final class NullUpscaleEngineTests: XCTestCase {
    func testProcessReturnsIdentity() async throws {
        let engine = NullUpscaleEngine()
        let rgba: [UInt8] = [
            255, 0, 0, 255,
            0, 255, 0, 255,
            0, 0, 255, 255,
            128, 128, 128, 255,
        ]
        let input = try PixelImage.packed(width: 2, height: 2, rgba: rgba)
        let output = try await engine.process(input)

        XCTAssertEqual(output.width, input.width)
        XCTAssertEqual(output.height, input.height)
        XCTAssertEqual(output.rgba, input.rgba)
        XCTAssertEqual(output.bytesPerRow, input.bytesPerRow)
    }

    func testProcessPreservesPixelSamples() async throws {
        let engine = NullUpscaleEngine()
        let input = try PixelImage.packed(
            width: 1,
            height: 1,
            rgba: [10, 20, 30, 40]
        )
        let output = try await engine.process(input)
        let pixel = output.pixel(x: 0, y: 0)
        XCTAssertEqual(pixel.r, 10)
        XCTAssertEqual(pixel.g, 20)
        XCTAssertEqual(pixel.b, 30)
        XCTAssertEqual(pixel.a, 40)
    }
}
