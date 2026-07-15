//
//  DownsampleMathTests.swift
//  AidokuImagesTests
//

import AidokuImages
import XCTest

final class DownsampleMathTests: XCTestCase {
    func testNoUpscale() {
        let scale = DownsampleMath.scale(
            sourceWidth: 100,
            sourceHeight: 200,
            targetWidth: 400,
            targetHeight: 800
        )
        XCTAssertEqual(scale, 1)
        XCTAssertNil(
            DownsampleMath.finalSize(
                sourceWidth: 100,
                sourceHeight: 200,
                targetWidth: 400,
                targetHeight: 800
            )
        )
    }

    func testUniformFitWidth() {
        // 1000x500 into width 100, height inf → scale 0.1 → 100x50
        let scale = DownsampleMath.scale(
            sourceWidth: 1000,
            sourceHeight: 500,
            targetWidth: 100,
            targetHeight: .infinity
        )
        XCTAssertEqual(scale, 0.1, accuracy: 1e-9)
        let size = DownsampleMath.finalSize(
            sourceWidth: 1000,
            sourceHeight: 500,
            targetWidth: 100,
            targetHeight: .infinity
        )
        XCTAssertEqual(size?.width, 100)
        XCTAssertEqual(size?.height, 50)
    }

    func testUniformFitHeightConstrained() {
        // 1000x1000 into 200x100 → scale 0.1 → 100x100
        let size = DownsampleMath.finalSize(
            sourceWidth: 1000,
            sourceHeight: 1000,
            targetWidth: 200,
            targetHeight: 100
        )
        XCTAssertEqual(size?.width, 100)
        XCTAssertEqual(size?.height, 100)
    }

    func testMaxPixelSizeIncludesScaleFactor() {
        let maxPx = DownsampleMath.maxPixelSize(
            sourceWidth: 1000,
            sourceHeight: 500,
            targetWidth: 100,
            targetHeight: .infinity,
            scaleFactor: 2
        )
        // final 100x50 → max 100 * 2 = 200
        XCTAssertEqual(maxPx, 200)
    }

    func testProcessorDoesNotUpscale() async throws {
        let image = ImageData(width: 10, height: 20, color: .white)
        let processor = DownsampleProcessor(width: 100, height: 200)
        let out = try await processor.process(image)
        XCTAssertEqual(out.width, 10)
        XCTAssertEqual(out.height, 20)
    }

    func testProcessorDownsamples() async throws {
        let image = ImageData(width: 100, height: 50, color: .black)
        let processor = DownsampleProcessor(width: 50, height: 50)
        let out = try await processor.process(image)
        XCTAssertEqual(out.width, 50)
        XCTAssertEqual(out.height, 25)
    }
}
