//
//  ReaderViewModelTests.swift
//  AidokuReaderKitTests
//

import AidokuDomain
import AidokuReaderKit
import XCTest

final class ReaderViewModelTests: XCTestCase {
    private func makeChapter(key: String = "c1", number: Float = 1) -> ChapterDTO {
        ChapterDTO(
            id: ChapterID(sourceKey: "src", mangaKey: "m", chapterKey: key),
            title: "Chapter \(key)",
            chapterNumber: number
        )
    }

    private func makePages(count: Int, chapter: ChapterDTO) -> [ReaderPage] {
        (0..<count).map { i in
            ReaderPage(
                chapterID: chapter.id,
                index: i,
                kind: .image,
                imageURL: "https://example.com/\(i).jpg"
            )
        }
    }

    func testApplyPagesLoadedUpdatesState() {
        var vm = ReaderViewModel(configuration: .default)
        let chapter = makeChapter()
        let pages = makePages(count: 5, chapter: chapter)

        vm.apply(.chapterChanged(chapter))
        vm.apply(.pagesLoaded(chapter: chapter.id, pages: pages))
        vm.apply(.pageChanged(page: 3, position: 0.5, totalPages: 5))

        XCTAssertEqual(vm.state.pages.count, 5)
        XCTAssertEqual(vm.state.currentPage, 3)
        XCTAssertEqual(vm.state.totalPages, 5)
        XCTAssertEqual(vm.state.toolbar.currentPage, 3)
        XCTAssertEqual(vm.state.toolbar.totalPages, 5)
    }

    func testTapInLeftZoneRTLAdvances() {
        var config = ReaderConfiguration.default
        config.readingMode = .rtl
        config.tapZones = .leftRight
        config.invertTapZones = false

        var vm = ReaderViewModel(configuration: config)
        let chapter = makeChapter()
        vm.apply(.chapterChanged(chapter))
        vm.apply(.pagesLoaded(chapter: chapter.id, pages: makePages(count: 10, chapter: chapter)))
        vm.apply(.pageChanged(page: 5, position: nil, totalPages: 10))

        // In RTL, moveLeft advances forward through the manga.
        let action = vm.handleTap(at: ReaderPoint(x: 0.1, y: 0.5))
        XCTAssertEqual(action, .nextPage)
    }

    func testTapInLeftZoneLTRGoesPrevious() {
        var config = ReaderConfiguration.default
        config.readingMode = .ltr
        config.tapZones = .leftRight

        var vm = ReaderViewModel(configuration: config)
        let chapter = makeChapter()
        vm.apply(.chapterChanged(chapter))
        vm.apply(.pagesLoaded(chapter: chapter.id, pages: makePages(count: 10, chapter: chapter)))
        vm.apply(.pageChanged(page: 5, position: nil, totalPages: 10))

        let action = vm.handleTap(at: ReaderPoint(x: 0.1, y: 0.5))
        XCTAssertEqual(action, .previousPage)
    }

    func testTapCenterTogglesBars() {
        var config = ReaderConfiguration.default
        config.tapZones = .leftRight
        var vm = ReaderViewModel(configuration: config)

        let action = vm.handleTap(at: ReaderPoint(x: 0.5, y: 0.5))
        XCTAssertEqual(action, .toggleBars)
    }

    func testDisabledTapZonesAlwaysToggle() {
        var config = ReaderConfiguration.default
        config.tapZones = .disabled
        var vm = ReaderViewModel(configuration: config)

        XCTAssertEqual(vm.handleTap(at: ReaderPoint(x: 0.1, y: 0.5)), .toggleBars)
        XCTAssertEqual(vm.handleTap(at: ReaderPoint(x: 0.9, y: 0.5)), .toggleBars)
    }

    func testSliderRoundTrip() {
        var config = ReaderConfiguration.default
        config.readingMode = .ltr
        var vm = ReaderViewModel(configuration: config)
        let chapter = makeChapter()
        vm.apply(.pagesLoaded(chapter: chapter.id, pages: makePages(count: 11, chapter: chapter)))
        vm.apply(.pageChanged(page: 1, position: nil, totalPages: 11))

        // Midpoint of 11 pages → page 6
        let page = vm.page(forSliderValue: 0.5)
        XCTAssertEqual(page, 6)
    }

    func testRTLSliderIsReversed() {
        var config = ReaderConfiguration.default
        config.readingMode = .rtl
        var vm = ReaderViewModel(configuration: config)
        let chapter = makeChapter()
        vm.apply(.pagesLoaded(chapter: chapter.id, pages: makePages(count: 11, chapter: chapter)))
        vm.apply(.pageChanged(page: 1, position: nil, totalPages: 11))

        // In RTL, slider value 0 maps to last page.
        let page = vm.page(forSliderValue: 0)
        XCTAssertEqual(page, 11)
    }

    func testSetLocalPageClampsAndCompletes() {
        var vm = ReaderViewModel()
        let chapter = makeChapter()
        vm.apply(.pagesLoaded(chapter: chapter.id, pages: makePages(count: 3, chapter: chapter)))
        vm.apply(.pageChanged(page: 1, position: nil, totalPages: 3))

        vm.setLocalPage(99)
        XCTAssertEqual(vm.state.currentPage, 3)
        XCTAssertTrue(vm.state.completed)
    }

    func testTextContentDetection() {
        var vm = ReaderViewModel()
        let chapter = makeChapter()
        let pages = [
            ReaderPage(chapterID: chapter.id, index: 0, kind: .text, text: "# Hello"),
            ReaderPage(chapterID: chapter.id, index: 1, kind: .text, text: "World"),
        ]
        vm.apply(.pagesLoaded(chapter: chapter.id, pages: pages))
        XCTAssertTrue(vm.state.isTextContent)
    }

    func testDisplayIndexSkipsTransitions() {
        var vm = ReaderViewModel()
        let chapter = makeChapter()
        let pages = [
            ReaderPage(chapterID: chapter.id, index: 0, kind: .previousTransition),
            ReaderPage(chapterID: chapter.id, index: 1, kind: .image, imageURL: "a"),
            ReaderPage(chapterID: chapter.id, index: 2, kind: .image, imageURL: "b"),
            ReaderPage(chapterID: chapter.id, index: 3, kind: .nextTransition),
        ]
        vm.apply(.pagesLoaded(chapter: chapter.id, pages: pages))
        XCTAssertEqual(vm.displayIndex(forContentPage: 1), 1)
        XCTAssertEqual(vm.displayIndex(forContentPage: 2), 2)
        XCTAssertEqual(vm.state.totalPages, 2)
    }
}
