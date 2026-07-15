//
//  DoublePageLayoutTests.swift
//  AidokuReaderKitTests
//

import AidokuReaderKit
import XCTest

final class DoublePageLayoutTests: XCTestCase {
    func testForceSingle() {
        let slots = DoublePageLayout.slots(totalPages: 5, forceSingle: true)
        XCTAssertEqual(slots.count, 5)
        XCTAssertEqual(slots[0], .single(1))
        XCTAssertEqual(slots[4], .single(5))
    }

    func testSpreadPairing() {
        let slots = DoublePageLayout.slots(totalPages: 5, offset: false, forceSingle: false)
        XCTAssertEqual(slots.count, 3)
        XCTAssertEqual(slots[0], .spread(leading: 1, trailing: 2))
        XCTAssertEqual(slots[1], .spread(leading: 3, trailing: 4))
        XCTAssertEqual(slots[2], .single(5))
    }

    func testOffsetCover() {
        let slots = DoublePageLayout.slots(totalPages: 5, offset: true, forceSingle: false)
        XCTAssertEqual(slots.first, .single(1))
        XCTAssertEqual(slots[1], .spread(leading: 2, trailing: 3))
    }

    func testSlotIndexContaining() {
        let slots = DoublePageLayout.slots(totalPages: 4, forceSingle: false)
        XCTAssertEqual(DoublePageLayout.slotIndex(containing: 1, in: slots), 0)
        XCTAssertEqual(DoublePageLayout.slotIndex(containing: 2, in: slots), 0)
        XCTAssertEqual(DoublePageLayout.slotIndex(containing: 3, in: slots), 1)
    }

    func testVisualOrderRTL() {
        let order = DoublePageLayout.visualOrder(
            leading: 1,
            trailing: 2,
            direction: .rightToLeft
        )
        XCTAssertEqual(order.left, 2)
        XCTAssertEqual(order.right, 1)
    }

    func testConfigurationAutoLandscape() {
        var config = ReaderConfiguration.default
        config.pagedPageLayout = .auto
        let landscape = ReaderSize(width: 1200, height: 800)
        let portrait = ReaderSize(width: 400, height: 800)
        XCTAssertTrue(config.usesDoublePages(viewport: landscape))
        XCTAssertFalse(config.usesDoublePages(viewport: portrait))

        let slots = DoublePageLayout.slots(
            totalPages: 4,
            configuration: config,
            viewport: landscape
        )
        XCTAssertEqual(slots.count, 2)
    }
}
