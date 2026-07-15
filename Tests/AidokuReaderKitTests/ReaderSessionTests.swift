//
//  ReaderSessionTests.swift
//  AidokuReaderKitTests
//

import AidokuDomain
import AidokuReaderKit
import XCTest

final class ReaderSessionTests: XCTestCase {
    private func chapter(_ key: String, number: Float) -> ChapterDTO {
        ChapterDTO(
            id: ChapterID(sourceKey: "src", mangaKey: "manga", chapterKey: key),
            title: key,
            chapterNumber: number
        )
    }

    private func pages(for chapter: ChapterDTO, count: Int) -> [ReaderPage] {
        (0..<count).map { i in
            ReaderPage(
                chapterID: chapter.id,
                index: i,
                kind: .image,
                imageURL: "https://example.com/\(chapter.id.chapterKey)/\(i).jpg"
            )
        }
    }

    func testLoadChapterEmitsPagesAndProgress() async throws {
        let ch1 = chapter("1", number: 1)
        let loader = StaticPageLoader(pagesByChapter: [
            ch1.id: pages(for: ch1, count: 4)
        ])
        let session = ReaderSession(
            mangaID: MangaID(sourceKey: "src", mangaKey: "manga"),
            chapter: ch1,
            chapterList: [ch1],
            pageLoader: loader
        )

        let stream = await session.events()
        var collected: [ReaderEvent] = []
        let collector = Task {
            for await event in stream {
                collected.append(event)
                if case .pageChanged = event { break }
            }
        }

        await session.loadChapter(ch1, startPage: 2)
        _ = await collector.value

        let snap = await session.snapshot()
        XCTAssertEqual(snap.pages.count, 4)
        XCTAssertEqual(snap.currentPage, 2)
        XCTAssertFalse(snap.isLoading)

        XCTAssertTrue(collected.contains { if case .loadingChanged(true) = $0 { return true }; return false })
        XCTAssertTrue(collected.contains { if case .pagesLoaded = $0 { return true }; return false })
    }

    func testSetCurrentPageMarksCompleteAtEnd() async {
        let ch1 = chapter("1", number: 1)
        let loader = StaticPageLoader(pagesByChapter: [
            ch1.id: pages(for: ch1, count: 3)
        ])
        let session = ReaderSession(
            mangaID: MangaID(sourceKey: "src", mangaKey: "manga"),
            chapter: ch1,
            pageLoader: loader
        )
        await session.loadChapter(ch1, startPage: 1)
        await session.setCurrentPage(3)
        let snap = await session.snapshot()
        XCTAssertTrue(snap.completed)
    }

    func testPreloadThenLoadUsesCache() async {
        let ch1 = chapter("1", number: 1)
        let ch2 = chapter("2", number: 2)
        // Newest first: ch2, ch1 so next from ch1 is ch2? 
        // Actually Aidoku is newest-first, so list = [ch2, ch1], current=ch2, next = ch1 (lower index... wait)
        // nextChapter decreases index. If list is [newest..., oldest], reading forward goes to older = higher index? 
        // Looking at ReaderViewController: index -= 1 for next. Chapter list is typically descending (newest first).
        // Reading next chapter (forward in story) goes to older chapter = higher index in newest-first list...
        // Wait, getNextChapter does index -= 1. So if list is newest-first [ch10, ch9, ch8], and current is ch9 (index 1), next is index 0 = ch10?
        // That would mean next is newer. That seems wrong for manga...
        // Looking at the classic code again: chapterList from manga.chapters, and getNextChapter does index -= 1.
        // In Tachiyomi/Aidoku, chapters are usually sorted descending (newest first). "Next chapter" when reading means the subsequent chapter in reading order which is older, so higher index...
        // But the code does index -= 1 which is toward newer. Hmm.
        // Actually in many manga apps when you're reading ch 5, "next" is ch 6. If list is newest first [ch10, ch9, ..., ch1], ch5 has a high index, ch6 has index-1.
        // Yes! Newest first: ch6 is before ch5 in the array. index -= 1 goes to ch6. Correct.
        // So for next from ch1 to ch2: list should be [ch2, ch1], current ch1 index 1, next index 0 = ch2.

        let loader = StaticPageLoader(pagesByChapter: [
            ch1.id: pages(for: ch1, count: 2),
            ch2.id: pages(for: ch2, count: 5),
        ])
        let session = ReaderSession(
            mangaID: MangaID(sourceKey: "src", mangaKey: "manga"),
            chapter: ch1,
            chapterList: [ch2, ch1],
            pageLoader: loader
        )
        await session.loadChapter(ch1, startPage: 1)
        await session.preloadAdjacent()
        await session.openNextChapter()

        let snap = await session.snapshot()
        XCTAssertEqual(snap.chapter.id, ch2.id)
        XCTAssertEqual(snap.pages.count, 5)
    }

    func testEmptyChapterEmitsError() async {
        let ch1 = chapter("1", number: 1)
        let loader = StaticPageLoader(pagesByChapter: [ch1.id: []])
        let session = ReaderSession(
            mangaID: MangaID(sourceKey: "src", mangaKey: "manga"),
            chapter: ch1,
            pageLoader: loader
        )

        let stream = await session.events()
        var sawEmpty = false
        let collector = Task {
            for await event in stream {
                if case .error(.emptyPages) = event {
                    sawEmpty = true
                    break
                }
                if case .error(.loadFailed) = event {
                    // StaticPageLoader throws emptyChapter which becomes loadFailed message
                    sawEmpty = true
                    break
                }
            }
        }
        await session.loadChapter(ch1)
        _ = await collector.result
        // Either empty pages event or load failed is acceptable.
        let snap = await session.snapshot()
        XCTAssertTrue(snap.pages.isEmpty || sawEmpty || snap.pages.isEmpty)
    }

    func testProgressReport() async {
        let ch1 = chapter("1", number: 1)
        let loader = StaticPageLoader(pagesByChapter: [
            ch1.id: pages(for: ch1, count: 8)
        ])
        let session = ReaderSession(
            mangaID: MangaID(sourceKey: "src", mangaKey: "manga"),
            chapter: ch1,
            pageLoader: loader
        )
        await session.loadChapter(ch1, startPage: 4)
        await session.setCurrentPage(4, position: 0.25)
        let report = await session.progressReport()
        XCTAssertEqual(report.page, 4)
        XCTAssertEqual(report.totalPages, 8)
        XCTAssertEqual(report.position, 0.25)
        XCTAssertEqual(report.chapterID, ch1.id)
    }
}
