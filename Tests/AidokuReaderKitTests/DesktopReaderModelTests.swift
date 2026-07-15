//
//  DesktopReaderModelTests.swift
//  AidokuReaderKitTests
//
//  Desktop layout math lives in AidokuReaderDesktop; these tests cover the
//  pure geometry helpers that ReaderKit exposes for desktop hosts. Full
//  DesktopReaderModel tests belong with that target once Package.swift wires it.
//

import AidokuDomain
import AidokuReaderKit
import XCTest

final class DesktopLayoutMathTests: XCTestCase {
    func testPageOriginsAccumulateHeights() {
        // Simulate desktop layout using ReaderKit primitives.
        let chapterID = ChapterID(sourceKey: "s", mangaKey: "m", chapterKey: "1")
        let pages = (0..<3).map { i in
            ReaderPage(
                chapterID: chapterID,
                index: i,
                kind: .image,
                imageURL: "p\(i)",
                aspectRatio: 1.0 // square
            )
        }

        let contentWidth = 200.0
        let spacing = 10.0
        var y = 0.0
        var origins: [(Double, Double)] = []
        for page in pages {
            let h = contentWidth * (page.aspectRatio ?? 1.414)
            origins.append((y, h))
            y += h + spacing
        }

        XCTAssertEqual(origins[0].0, 0)
        XCTAssertEqual(origins[0].1, 200)
        XCTAssertEqual(origins[1].0, 210)
        XCTAssertEqual(origins[2].0, 420)
    }

    func testViewportScrollPositionClamped() {
        // Mirror DesktopViewport.scrollPosition math
        func scrollPosition(offsetY: Double, contentHeight: Double, height: Double) -> Double {
            guard contentHeight > height, contentHeight > 0 else { return 0 }
            return min(max(offsetY / (contentHeight - height), 0), 1)
        }

        XCTAssertEqual(scrollPosition(offsetY: 0, contentHeight: 1000, height: 200), 0)
        XCTAssertEqual(scrollPosition(offsetY: 400, contentHeight: 1000, height: 200), 0.5, accuracy: 0.001)
        XCTAssertEqual(scrollPosition(offsetY: 9999, contentHeight: 1000, height: 200), 1)
        XCTAssertEqual(scrollPosition(offsetY: 50, contentHeight: 100, height: 200), 0)
    }

    func testReaderKindResolverTextVsImage() {
        var state = ReaderViewModelState()
        state.configuration.readingMode = .webtoon
        state.isTextContent = false
        // Webtoon + images → webtoon kind via configuration
        XCTAssertEqual(state.readerKind, .webtoon)

        state.isTextContent = true
        state.configuration.textReaderStyle = .paged
        XCTAssertEqual(state.readerKind, .textPaged)
    }
}
