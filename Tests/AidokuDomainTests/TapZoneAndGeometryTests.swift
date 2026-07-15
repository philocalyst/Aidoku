//
//  TapZoneAndGeometryTests.swift
//  AidokuDomainTests
//

import AidokuDomain
import XCTest

final class TapZoneAndGeometryTests: XCTestCase {
    func testRectContains() {
        let rect = Rect(x: 0, y: 0, width: 0.5, height: 1)
        XCTAssertTrue(rect.contains(x: 0.25, y: 0.5))
        XCTAssertFalse(rect.contains(x: 0.75, y: 0.5))
        XCTAssertFalse(rect.contains(x: 0.5, y: 0.5)) // max edge exclusive
    }

    func testRectIntersection() {
        let a = Rect(x: 0, y: 0, width: 1, height: 1)
        let b = Rect(x: 0.5, y: 0.5, width: 1, height: 1)
        let i = try XCTUnwrap(a.intersection(b))
        XCTAssertEqual(i.x, 0.5, accuracy: 0.0001)
        XCTAssertEqual(i.width, 0.5, accuracy: 0.0001)
    }

    func testLeftRightZones() {
        XCTAssertEqual(TapZone.leftRight.regionType(x: 0.1, y: 0.5), .left)
        XCTAssertEqual(TapZone.leftRight.regionType(x: 0.9, y: 0.5), .right)
        XCTAssertNil(TapZone.leftRight.regionType(x: 0.5, y: 0.5))
    }

    func testKindleZones() {
        XCTAssertEqual(TapZone.kindle.regionType(x: 0.1, y: 0.5), .left)
        XCTAssertEqual(TapZone.kindle.regionType(x: 0.7, y: 0.5), .right)
        // Top third has no region in kindle layout
        XCTAssertNil(TapZone.kindle.regionType(x: 0.5, y: 0.1))
    }

    func testDefaultTapZonesMapping() {
        XCTAssertEqual(DefaultTapZones.leftRight.tapZone, TapZone.leftRight)
        XCTAssertNil(DefaultTapZones.automatic.tapZone)
        XCTAssertNil(DefaultTapZones.disabled.tapZone)
        XCTAssertEqual(DefaultTapZones.kindle.rawValue, "kindle")
    }

    func testTapZoneCodable() throws {
        let data = try JSONEncoder().encode(TapZone.edge)
        let decoded = try JSONDecoder().decode(TapZone.self, from: data)
        XCTAssertEqual(decoded.regions.count, TapZone.edge.regions.count)
        XCTAssertEqual(decoded.regionType(x: 0.1, y: 0.5), .right)
    }
}
