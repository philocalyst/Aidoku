//
//  PathsTests.swift
//  AidokuPlatformTests
//

import AidokuPlatform
import XCTest

final class PathsTests: XCTestCase {
    func testDefaultPathsAreAbsoluteAndDistinct() {
        let paths = AppPaths.default(bundleIdentifier: "xyz.skitty.Aidoku.tests")
        XCTAssertFalse(paths.applicationSupport.path.isEmpty)
        XCTAssertFalse(paths.documents.path.isEmpty)
        XCTAssertTrue(
            paths.caches.path.contains("xyz.skitty.Aidoku.tests")
                || paths.applicationSupport.path.contains("xyz.skitty.Aidoku.tests")
        )
        XCTAssertNotEqual(paths.applicationSupport, paths.caches)
        XCTAssertTrue(FileManager.default.fileExists(atPath: paths.applicationSupport.path))
    }

    func testSupportSubdirectoryCreated() {
        let paths = AppPaths.default(bundleIdentifier: "xyz.skitty.Aidoku.tests")
        let sub = paths.supportSubdirectory("Sources", "Local")
        XCTAssertTrue(FileManager.default.fileExists(atPath: sub.path))
        XCTAssertTrue(sub.path.contains("Sources"))
    }

    func testNullPathsProvider() {
        let provider = NullPathsProvider()
        XCTAssertFalse(provider.paths.bundleIdentifier.isEmpty)
    }
}
