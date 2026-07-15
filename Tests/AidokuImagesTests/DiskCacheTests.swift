//
//  DiskCacheTests.swift
//  AidokuImagesTests
//

import AidokuImages
import XCTest

final class DiskCacheTests: XCTestCase {
    func testRoundTrip() throws {
        let cache = try DiskCache.temporary(sizeLimit: 1024 * 1024)
        defer { try? cache.removeAll() }

        let payload = Data([1, 2, 3, 4, 5])
        try cache.setData(payload, forKey: "k1")
        XCTAssertEqual(try cache.data(forKey: "k1"), payload)
    }

    func testSizeLimitEvictsOldest() throws {
        let cache = try DiskCache.temporary(sizeLimit: 50)
        defer { try? cache.removeAll() }

        try cache.setData(Data(repeating: 1, count: 30), forKey: "old")
        // Ensure older mtime ordering.
        Thread.sleep(forTimeInterval: 0.05)
        try cache.setData(Data(repeating: 2, count: 30), forKey: "new")

        let size = try cache.totalSize()
        XCTAssertLessThanOrEqual(size, 50)
        XCTAssertNil(try cache.data(forKey: "old"))
        XCTAssertEqual(try cache.data(forKey: "new")?.count, 30)
    }

    func testRemoveAll() throws {
        let cache = try DiskCache.temporary()
        try cache.setData(Data([9]), forKey: "x")
        try cache.removeAll()
        XCTAssertNil(try cache.data(forKey: "x"))
        XCTAssertEqual(try cache.totalSize(), 0)
    }
}
