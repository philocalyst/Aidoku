//
//  TapZoneHitTestingTests.swift
//  AidokuReaderKitTests
//

import AidokuReaderKit
import XCTest

final class TapZoneHitTestingTests: XCTestCase {
    // MARK: - leftRight

    func testLeftRightLeftThirdMovesLeft() {
        let action = TapZoneHitTesting.action(
            at: ReaderPoint(x: 0.1, y: 0.5),
            zone: .leftRight,
            invert: false
        )
        XCTAssertEqual(action, .moveLeft)
    }

    func testLeftRightRightThirdMovesRight() {
        let action = TapZoneHitTesting.action(
            at: ReaderPoint(x: 0.9, y: 0.5),
            zone: .leftRight,
            invert: false
        )
        XCTAssertEqual(action, .moveRight)
    }

    func testLeftRightCenterTogglesChrome() {
        let action = TapZoneHitTesting.action(
            at: ReaderPoint(x: 0.5, y: 0.5),
            zone: .leftRight,
            invert: false
        )
        XCTAssertEqual(action, .toggleChrome)
    }

    func testLeftRightInvertSwapsDirections() {
        let left = TapZoneHitTesting.action(
            at: ReaderPoint(x: 0.1, y: 0.5),
            zone: .leftRight,
            invert: true
        )
        let right = TapZoneHitTesting.action(
            at: ReaderPoint(x: 0.9, y: 0.5),
            zone: .leftRight,
            invert: true
        )
        XCTAssertEqual(left, .moveRight)
        XCTAssertEqual(right, .moveLeft)
    }

    // MARK: - lShaped

    func testLShapedTopBandIsLeft() {
        let action = TapZoneHitTesting.action(
            at: ReaderPoint(x: 0.5, y: 0.1),
            zone: .lShaped
        )
        XCTAssertEqual(action, .moveLeft)
    }

    func testLShapedBottomLeftIsRight() {
        // bottom band of l-shaped is type .right for x in 0..<2/3
        let action = TapZoneHitTesting.action(
            at: ReaderPoint(x: 0.2, y: 0.8),
            zone: .lShaped
        )
        XCTAssertEqual(action, .moveRight)
    }

    func testLShapedRightColumnIsRight() {
        let action = TapZoneHitTesting.action(
            at: ReaderPoint(x: 0.85, y: 0.5),
            zone: .lShaped
        )
        XCTAssertEqual(action, .moveRight)
    }

    // MARK: - kindle

    func testKindleLowerLeftIsLeft() {
        let action = TapZoneHitTesting.action(
            at: ReaderPoint(x: 0.15, y: 0.6),
            zone: .kindle
        )
        XCTAssertEqual(action, .moveLeft)
    }

    func testKindleLowerRightIsRight() {
        let action = TapZoneHitTesting.action(
            at: ReaderPoint(x: 0.7, y: 0.6),
            zone: .kindle
        )
        XCTAssertEqual(action, .moveRight)
    }

    func testKindleTopBandTogglesChrome() {
        // kindle regions start at y = 1/3
        let action = TapZoneHitTesting.action(
            at: ReaderPoint(x: 0.5, y: 0.1),
            zone: .kindle
        )
        XCTAssertEqual(action, .toggleChrome)
    }

    // MARK: - edge

    func testEdgeSideColumnsAreRight() {
        let leftEdge = TapZoneHitTesting.action(
            at: ReaderPoint(x: 0.1, y: 0.5),
            zone: .edge
        )
        let rightEdge = TapZoneHitTesting.action(
            at: ReaderPoint(x: 0.9, y: 0.5),
            zone: .edge
        )
        XCTAssertEqual(leftEdge, .moveRight)
        XCTAssertEqual(rightEdge, .moveRight)
    }

    func testEdgeBottomCenterIsLeft() {
        let action = TapZoneHitTesting.action(
            at: ReaderPoint(x: 0.5, y: 0.85),
            zone: .edge
        )
        XCTAssertEqual(action, .moveLeft)
    }

    // MARK: - disabled / nil zone

    func testNilZoneTogglesChrome() {
        let action = TapZoneHitTesting.action(
            at: ReaderPoint(x: 0.1, y: 0.5),
            zone: nil
        )
        XCTAssertEqual(action, .toggleChrome)
    }

    func testDisabledPresetYieldsNilZone() {
        XCTAssertNil(DefaultTapZones.disabled.tapZone)
        let zone = TapZoneHitTesting.effectiveZone(preset: .disabled, readerKind: .paged)
        XCTAssertNil(zone)
    }

    // MARK: - automatic resolution

    func testAutomaticPagedUsesLeftRight() {
        let zone = TapZoneHitTesting.resolveAutomatic(for: .paged)
        XCTAssertEqual(zone, .leftRight)
    }

    func testAutomaticWebtoonUsesLShaped() {
        let zone = TapZoneHitTesting.resolveAutomatic(for: .webtoon)
        XCTAssertEqual(zone, .lShaped)
    }

    func testAutomaticTextPagedUsesLeftRight() {
        XCTAssertEqual(TapZoneHitTesting.resolveAutomatic(for: .textPaged), .leftRight)
    }

    func testAutomaticTextScrollUsesLShaped() {
        XCTAssertEqual(TapZoneHitTesting.resolveAutomatic(for: .textScroll), .lShaped)
    }

    // MARK: - absolute coordinates

    func testAbsolutePointNormalization() {
        let action = TapZoneHitTesting.action(
            absolutePoint: ReaderPoint(x: 30, y: 100),
            viewport: ReaderSize(width: 300, height: 600),
            zone: .leftRight
        )
        // x = 0.1 → left third
        XCTAssertEqual(action, .moveLeft)
    }

    // MARK: - region type helper

    func testRegionTypeWithoutInvert() {
        let type = TapZoneHitTesting.regionType(
            at: ReaderPoint(x: 0.9, y: 0.5),
            zone: .leftRight
        )
        XCTAssertEqual(type, .right)
    }

    // MARK: - geometry contains

    func testReaderRectContainsEdges() {
        let rect = ReaderRect(x: 0, y: 0, width: 1.0 / 3.0, height: 1)
        XCTAssertTrue(rect.contains(ReaderPoint(x: 0, y: 0)))
        XCTAssertTrue(rect.contains(ReaderPoint(x: 1.0 / 3.0, y: 0.5)))
        XCTAssertFalse(rect.contains(ReaderPoint(x: 0.5, y: 0.5)))
    }
}
