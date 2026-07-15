//
//  ReaderConfigurationTests.swift
//  AidokuReaderKitTests
//

import AidokuDomain
import AidokuReaderKit
import XCTest

final class ReaderConfigurationTests: XCTestCase {
    func testDefaultMatchesClassicAidokuDefaults() {
        let config = ReaderConfiguration.default
        XCTAssertEqual(config.readingMode, .rtl)
        XCTAssertTrue(config.skipDuplicateChapters)
        XCTAssertTrue(config.markDuplicateChapters)
        XCTAssertFalse(config.downsampleImages)
        XCTAssertFalse(config.upscaleImages)
        XCTAssertEqual(config.upscaleMaxHeight, 2000)
        XCTAssertFalse(config.cropBorders)
        XCTAssertEqual(config.backgroundColor, .black)
        XCTAssertEqual(config.pagesToPreload, 2)
        XCTAssertEqual(config.tapZones, .disabled)
        XCTAssertEqual(config.pagedPageLayout, .auto)
        XCTAssertTrue(config.verticalInfiniteScroll)
        XCTAssertEqual(config.pillarboxAmount, 15)
        XCTAssertEqual(config.textReaderStyle, .scroll)
        XCTAssertEqual(config.textFontSize, 18)
    }

    func testDirectionDerivedFromMode() {
        XCTAssertEqual(ReaderConfiguration(readingMode: .rtl).direction, .rightToLeft)
        XCTAssertEqual(ReaderConfiguration(readingMode: .ltr).direction, .leftToRight)
        XCTAssertEqual(ReaderConfiguration(readingMode: .vertical).direction, .vertical)
        XCTAssertEqual(ReaderConfiguration(readingMode: .webtoon).direction, .vertical)
        XCTAssertEqual(ReaderConfiguration(readingMode: .continuous).direction, .vertical)
    }

    func testWebtoonSpacing() {
        XCTAssertEqual(ReaderConfiguration(readingMode: .webtoon).webtoonPageSpacing, 0)
        XCTAssertEqual(ReaderConfiguration(readingMode: .continuous).webtoonPageSpacing, 15)
    }

    func testDoublePagesAuto() {
        var config = ReaderConfiguration.default
        config.pagedPageLayout = .auto
        XCTAssertTrue(config.usesDoublePages(viewport: ReaderSize(width: 1000, height: 600)))
        XCTAssertFalse(config.usesDoublePages(viewport: ReaderSize(width: 400, height: 800)))
    }

    func testPillarboxActiveByOrientation() {
        var config = ReaderConfiguration.default
        config.pillarbox = true
        config.pillarboxOrientation = .portrait
        XCTAssertTrue(config.pillarboxActive(viewport: ReaderSize(width: 400, height: 800)))
        XCTAssertFalse(config.pillarboxActive(viewport: ReaderSize(width: 800, height: 400)))
    }

    func testFromDefaultsDictionary() {
        let defaults: [String: Any] = [
            "Reader.readingMode": "webtoon",
            "Reader.cropBorders": true,
            "Reader.tapZones": "kindle",
            "Reader.invertTapZones": true,
            "Reader.pagesToPreload": 4,
            "Reader.pillarboxAmount": 20,
            "Reader.textFontSize": 22,
            "Reader.backgroundColor": "white",
        ]
        let config = ReaderConfiguration.fromDefaults(defaults)
        XCTAssertEqual(config.readingMode, .webtoon)
        XCTAssertTrue(config.cropBorders)
        XCTAssertEqual(config.tapZones, .kindle)
        XCTAssertTrue(config.invertTapZones)
        XCTAssertEqual(config.pagesToPreload, 4)
        XCTAssertEqual(config.pillarboxAmount, 20)
        XCTAssertEqual(config.textFontSize, 22)
        XCTAssertEqual(config.backgroundColor, .white)
    }

    func testEffectiveTapZoneAutomatic() {
        var config = ReaderConfiguration.default
        config.tapZones = .automatic
        config.readingMode = .rtl
        XCTAssertEqual(config.effectiveTapZone(), .leftRight)

        config.readingMode = .webtoon
        XCTAssertEqual(config.effectiveTapZone(), .lShaped)
    }

    func testReadingModeFromSettingsLegacyScroll() {
        XCTAssertEqual(ReadingMode.fromSettings("scroll"), .webtoon)
        XCTAssertEqual(ReadingMode.fromSettings("rtl"), .rtl)
        XCTAssertEqual(ReadingMode(legacyInt: 4), .webtoon)
        XCTAssertEqual(ReadingMode.continuous.legacyInt, 5)
    }

    func testToolbarSliderDirection() {
        XCTAssertEqual(
            ReaderSliderDirection(direction: .rightToLeft),
            .backward
        )
        XCTAssertEqual(
            ReaderSliderDirection(direction: .leftToRight),
            .forward
        )
    }

    func testToolbarSliderValueRoundTrip() {
        let total = 10
        for page in 1...total {
            let value = ReaderToolbarModel.computeSliderValue(
                page: page,
                total: total,
                direction: .forward
            )
            let restored = ReaderToolbarModel.page(
                forSliderValue: value,
                total: total,
                direction: .forward
            )
            XCTAssertEqual(restored, page, "page \(page) round-trip failed")
        }
    }
}
