//
//  MemoryCacheTests.swift
//  AidokuImagesTests
//

import AidokuImages
import XCTest

final class MemoryCacheTests: XCTestCase {
    func testStoresAndRetrieves() {
        let cache = MemoryCache(costLimit: 1024 * 1024, countLimit: 100)
        let image = ImageData(width: 2, height: 2, color: .white)
        cache.setValue(image, forKey: "a")
        XCTAssertEqual(cache.value(forKey: "a"), image)
        XCTAssertEqual(cache.count, 1)
    }

    func testCostEvictionRemovesOldest() {
        // Each solid 10x10 image costs 400 bytes of RGBA + overhead; use tiny limit.
        let cache = MemoryCache(costLimit: 900, countLimit: 100)
        let a = ImageData(width: 10, height: 10, color: .white)
        let b = ImageData(width: 10, height: 10, color: .black)
        let c = ImageData(width: 10, height: 10, color: RGBAColor(r: 1, g: 2, b: 3))

        cache.setValue(a, forKey: "a")
        cache.setValue(b, forKey: "b")
        // Touch "a" so it becomes newest; "b" should be older.
        _ = cache.value(forKey: "a")
        cache.setValue(c, forKey: "c")

        // With cost limit ~900 and ~400 each, only two fit after eviction.
        XCTAssertLessThanOrEqual(cache.totalCost, 900)
        XCTAssertNil(cache.value(forKey: "b"), "LRU victim should be b")
        XCTAssertNotNil(cache.value(forKey: "a"))
        XCTAssertNotNil(cache.value(forKey: "c"))
    }

    func testCountLimitEviction() {
        let cache = MemoryCache(costLimit: Int.max, countLimit: 2)
        cache.setValue(ImageData(width: 1, height: 1, color: .white), forKey: "1")
        cache.setValue(ImageData(width: 1, height: 1, color: .black), forKey: "2")
        cache.setValue(ImageData(width: 1, height: 1, color: .clear), forKey: "3")
        XCTAssertEqual(cache.count, 2)
        XCTAssertNil(cache.value(forKey: "1"))
        XCTAssertNotNil(cache.value(forKey: "2"))
        XCTAssertNotNil(cache.value(forKey: "3"))
    }

    func testRemoveAll() {
        let cache = MemoryCache()
        cache.setValue(ImageData(width: 1, height: 1, color: .white), forKey: "x")
        cache.removeAll()
        XCTAssertEqual(cache.count, 0)
        XCTAssertEqual(cache.totalCost, 0)
    }
}
