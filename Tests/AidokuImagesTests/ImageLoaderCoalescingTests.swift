//
//  ImageLoaderCoalescingTests.swift
//  AidokuImagesTests
//

import AidokuImages
import XCTest

final class ImageLoaderCoalescingTests: XCTestCase {
    func testInflightCoalescingSingleFetch() async throws {
        let url = URL(string: "https://example.test/cover.png")!
        let image = ImageData(width: 4, height: 4, color: RGBAColor(r: 10, g: 20, b: 30))
        let data = ImageDecoder.encodeTestPattern(image)

        let stub = StubImageDataLoader(
            responses: [url.absoluteString: data],
            delayNanoseconds: 80_000_000 // 80ms so requests overlap
        )
        let memory = MemoryCache(costLimit: 10 * 1024 * 1024, countLimit: 100)
        let loader = ImageLoader(
            memoryCache: memory,
            diskCache: nil,
            dataLoader: stub
        )

        let request = ImageRequest(
            url: url,
            options: .init(
                storeOriginalData: false,
                storeInMemoryCache: true,
                readFromMemoryCache: true,
                readFromDiskCache: false
            )
        )

        async let a = loader.image(for: request)
        async let b = loader.image(for: request)
        async let c = loader.image(for: request)

        let results = try await [a, b, c]
        XCTAssertEqual(results.count, 3)
        XCTAssertEqual(results[0], image)
        XCTAssertEqual(results[1], image)
        XCTAssertEqual(results[2], image)

        let fetches = await stub.fetchCount(for: url.absoluteString)
        XCTAssertEqual(fetches, 1, "coalesced loads must share one network fetch")
    }

    func testMemoryCacheHitSkipsLoader() async throws {
        let url = URL(string: "https://example.test/cached.png")!
        let image = ImageData(width: 2, height: 2, color: .white)
        let data = ImageDecoder.encodeTestPattern(image)

        let stub = StubImageDataLoader(responses: [url.absoluteString: data])
        let memory = MemoryCache()
        let loader = ImageLoader(memoryCache: memory, diskCache: nil, dataLoader: stub)
        let request = ImageRequest(
            url: url,
            options: .init(storeOriginalData: false, readFromDiskCache: false)
        )

        _ = try await loader.image(for: request)
        _ = try await loader.image(for: request)

        let fetches = await stub.fetchCount(for: url.absoluteString)
        XCTAssertEqual(fetches, 1)
    }

    func testProcessorsIncludedInCacheKey() async throws {
        let url = URL(string: "https://example.test/page.png")!
        let image = ImageData(width: 40, height: 20, color: .white)
        let data = ImageDecoder.encodeTestPattern(image)
        let stub = StubImageDataLoader(responses: [url.absoluteString: data])
        let loader = ImageLoader(
            memoryCache: MemoryCache(),
            diskCache: nil,
            dataLoader: stub
        )

        let plain = ImageRequest(url: url, options: .init(storeOriginalData: false, readFromDiskCache: false))
        let down = ImageRequest(
            url: url,
            processors: [DownsampleProcessor(width: 20)],
            options: .init(storeOriginalData: false, readFromDiskCache: false)
        )

        let a = try await loader.image(for: plain)
        let b = try await loader.image(for: down)
        XCTAssertEqual(a.width, 40)
        XCTAssertEqual(b.width, 20)
        XCTAssertNotEqual(plain.cacheKey, down.cacheKey)
    }

    func testDataSourceDoesNotHitNetwork() async throws {
        let image = ImageData(width: 3, height: 3, color: .black)
        let data = ImageDecoder.encodeTestPattern(image)
        let stub = StubImageDataLoader(responses: [:])
        let loader = ImageLoader(memoryCache: MemoryCache(), diskCache: nil, dataLoader: stub)
        let result = try await loader.image(for: ImageRequest(data: data))
        XCTAssertEqual(result, image)
    }
}
