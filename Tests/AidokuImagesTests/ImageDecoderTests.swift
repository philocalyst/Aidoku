//
//  ImageDecoderTests.swift
//  AidokuImagesTests
//

import AidokuImages
import XCTest

final class ImageDecoderTests: XCTestCase {
    func testTestPatternRoundTrip() throws {
        let image = ImageData(width: 3, height: 2, color: RGBAColor(r: 1, g: 2, b: 3, a: 4))
        let data = ImageDecoder.encodeTestPattern(image)
        let decoded = try ImageDecoder.decode(data)
        XCTAssertEqual(decoded, image)
    }

    func testFormatDetection() {
        XCTAssertEqual(ImageFormat.detect(from: Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])), .png)
        XCTAssertEqual(ImageFormat.detect(from: Data([0xFF, 0xD8, 0xFF, 0xE0])), .jpeg)
        XCTAssertEqual(
            ImageFormat.detect(from: Data([0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0, 0x57, 0x45, 0x42, 0x50])),
            .webp
        )
        XCTAssertEqual(ImageFormat.detect(from: Data("GIF89a".utf8)), .gif)
        XCTAssertNil(ImageFormat.detect(from: Data([0x00, 0x01])))
    }

    func testGIFFirstFrameDecode() throws {
        // Minimal 1×1 red GIF89a
        let bytes: [UInt8] = [
            0x47, 0x49, 0x46, 0x38, 0x39, 0x61, // GIF89a
            0x01, 0x00, 0x01, 0x00, // 1x1
            0x80, 0x00, 0x00, // GCT flag, bg 0, aspect 0
            0xFF, 0x00, 0x00, // color 0 red
            0x00, 0x00, 0x00, // color 1 black
            0x2C, // image descriptor
            0x00, 0x00, 0x00, 0x00, // left, top
            0x01, 0x00, 0x01, 0x00, // 1x1
            0x00, // no LCT
            0x02, // LZW min code size
            0x02, 0x44, 0x01, // sub-block
            0x00, // block terminator
            0x3B, // trailer
        ]
        let data = Data(bytes)
        XCTAssertEqual(ImageFormat.detect(from: data), .gif)
        let frame = try GIFDecoder.decodeFirstFrame(data)
        XCTAssertEqual(frame.width, 1)
        XCTAssertEqual(frame.height, 1)
        XCTAssertEqual(frame.pixel(x: 0, y: 0).r, 255)
        XCTAssertEqual(frame.pixel(x: 0, y: 0).g, 0)
        XCTAssertEqual(frame.pixel(x: 0, y: 0).b, 0)
        XCTAssertEqual(frame.pixel(x: 0, y: 0).a, 255)

        // Via ImageDecoder facade
        let viaDecoder = try ImageDecoder.decode(data)
        XCTAssertEqual(viaDecoder, frame)
    }

    func testEmptyDataThrows() {
        XCTAssertThrowsError(try ImageDecoder.decode(Data())) { error in
            XCTAssertEqual(error as? ImageError, .emptyData)
        }
    }

    func testUpscaleHook() async throws {
        let image = ImageData(width: 2, height: 2, color: .white)
        let processor = UpscaleProcessor(handler: NearestNeighbor2xUpscaleHandler())
        let out = try await processor.process(image)
        XCTAssertEqual(out.width, 4)
        XCTAssertEqual(out.height, 4)
    }

    func testPageInterceptHook() async throws {
        struct DoubleSizeHandler: PageInterceptHandler {
            func processPage(
                data: Data?,
                image: ImageData?,
                context: ImageProcessingContext
            ) async throws -> PageInterceptResult {
                guard let image else { return .unchanged }
                return .image(image.resized(width: image.width * 2, height: image.height * 2))
            }
        }

        let image = ImageData(width: 5, height: 5, color: .black)
        let processor = PageInterceptProcessor(handler: DoubleSizeHandler())
        let out = try await processor.process(
            image,
            context: ImageProcessingContext(request: ImageRequest(data: Data()), originalData: nil)
        )
        XCTAssertEqual(out.width, 10)
        XCTAssertEqual(out.height, 10)
    }
}
