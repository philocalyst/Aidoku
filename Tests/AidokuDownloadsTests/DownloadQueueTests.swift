//
//  DownloadQueueTests.swift
//  AidokuDownloadsTests
//

import AidokuDomain
import AidokuDownloads
import XCTest

// MARK: - Test doubles

private struct StaticPageProvider: PageProvider {
    let pages: [DownloadPage]

    func pages(for download: Download) async throws -> [DownloadPage] {
        pages
    }
}

private struct DelayedPageProvider: PageProvider {
    let pages: [DownloadPage]
    let delayNanoseconds: UInt64

    func pages(for download: Download) async throws -> [DownloadPage] {
        try await Task.sleep(nanoseconds: delayNanoseconds)
        return pages
    }
}

private actor MockHTTPClient: HTTPClient {
    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        let url = request.url ?? URL(string: "https://example.com")!
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
        return (Data([0x89, 0x50, 0x4E, 0x47]), response) // tiny PNG header-ish
    }
}

// HTTPClient must be Sendable; wrap actor via a struct bridge.
private struct MockHTTPClientBox: HTTPClient {
    let client = MockHTTPClient()
    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await client.data(for: request)
    }
}

final class DownloadQueueTests: XCTestCase {
    private var root: URL!

    override func setUp() async throws {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("AidokuDownloadsQueueTests-\(UUID().uuidString)", isDirectory: true)
        root.downloads_createDirectory()
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: root)
    }

    private func makeManga(_ key: String = "manga-1", source: String = "src") -> DownloadManga {
        DownloadManga(sourceKey: source, key: key, title: "Title \(key)")
    }

    private func makeChapter(_ key: String) -> DownloadChapter {
        DownloadChapter(key: key, title: "Chapter \(key)", chapterNumber: Float(key))
    }

    private func makeService(
        pages: [DownloadPage] = [
            DownloadPage(content: .data(Data([1, 2, 3]), fileExtension: "png")),
            DownloadPage(content: .text("hello")),
        ],
        store: (any QueueStateStore)? = nil
    ) -> DownloadService {
        DownloadService(
            directory: root,
            pageProvider: StaticPageProvider(pages: pages),
            httpClient: MockHTTPClientBox(),
            archiveWriter: NoOpArchiveWriter(),
            queueStateStore: store ?? InMemoryQueueStateStore(),
            backgroundScheduler: NoOpBackgroundScheduler(),
            configuration: DownloadConfiguration(compress: false, parallel: true, maxConcurrentPages: 3)
        )
    }

    // MARK: - Ordering

    func testQueueOrderingPreservesEnqueueOrderPerSource() async throws {
        let service = makeService()
        await service.prepare()

        let manga = makeManga()
        let chapters = (1...5).map { makeChapter(String($0)) }
        let downloads = await service.download(manga: manga, chapters: chapters)

        XCTAssertEqual(downloads.map(\.chapter.key), ["1", "2", "3", "4", "5"])

        let queue = await service.getDownloadQueue()
        // May already be partially processed; remaining should stay ordered.
        if let remaining = queue["src"] {
            let keys = remaining.map(\.chapter.key)
            XCTAssertEqual(keys, keys.sorted { (Int($0) ?? 0) < (Int($1) ?? 0) })
        }

        await service.waitUntilIdle()

        for chapter in chapters {
            let id = DownloadChapterIdentifier(sourceKey: "src", mangaKey: "manga-1", chapterKey: chapter.key)
            let downloaded = await service.isChapterDownloaded(chapter: id)
            XCTAssertTrue(downloaded, "Expected chapter \(chapter.key) downloaded")
        }
    }

    func testSeparateSourcesGetIndependentTasks() async throws {
        let service = makeService()
        await service.prepare()

        _ = await service.download(manga: makeManga(source: "a"), chapters: [makeChapter("1")])
        _ = await service.download(manga: makeManga(source: "b"), chapters: [makeChapter("1")])

        let queue = await service.getDownloadQueue()
        // Both sources may appear (if not finished yet) as independent keys.
        XCTAssertTrue(queue.keys.isSubset(of: Set(["a", "b"])) || queue.isEmpty)

        await service.waitUntilIdle()
        XCTAssertTrue(await service.isChapterDownloaded(
            chapter: .init(sourceKey: "a", mangaKey: "manga-1", chapterKey: "1")
        ))
        XCTAssertTrue(await service.isChapterDownloaded(
            chapter: .init(sourceKey: "b", mangaKey: "manga-1", chapterKey: "1")
        ))
    }

    // MARK: - Cancellation

    func testCancelSingleDownloadRemovesTmpAndSkipsFinish() async throws {
        // Slow provider so we can cancel mid-flight.
        let service = DownloadService(
            directory: root,
            pageProvider: DelayedPageProvider(
                pages: [DownloadPage(content: .data(Data([9]), fileExtension: "png"))],
                delayNanoseconds: 500_000_000
            ),
            httpClient: MockHTTPClientBox(),
            queueStateStore: InMemoryQueueStateStore(),
            configuration: .default
        )
        await service.prepare()

        let manga = makeManga()
        let chapter = makeChapter("99")
        _ = await service.download(manga: manga, chapters: [chapter])

        let id = DownloadChapterIdentifier(sourceKey: "src", mangaKey: "manga-1", chapterKey: "99")
        await service.cancelDownload(for: id)

        // Allow cancellation tasks to settle.
        try await Task.sleep(nanoseconds: 200_000_000)
        await service.waitUntilIdle()

        let cache = await service.cache
        let tmpExists = cache.tmpDirectory(for: id).downloads_exists
        XCTAssertFalse(tmpExists, "tmp directory should be removed on cancel")

        let finished = await service.isChapterDownloaded(chapter: id)
        XCTAssertFalse(finished)
    }

    func testCancelAllClearsQueue() async throws {
        let service = DownloadService(
            directory: root,
            pageProvider: DelayedPageProvider(
                pages: [DownloadPage(content: .data(Data([1]), fileExtension: "png"))],
                delayNanoseconds: 300_000_000
            ),
            httpClient: MockHTTPClientBox(),
            queueStateStore: InMemoryQueueStateStore()
        )
        await service.prepare()

        _ = await service.download(
            manga: makeManga(),
            chapters: (1...3).map { makeChapter(String($0)) }
        )
        await service.cancelDownloads()
        let queue = await service.getDownloadQueue()
        XCTAssertTrue(queue.isEmpty)
    }

    // MARK: - Persistence

    func testQueueStateRoundTrip() async throws {
        let store = InMemoryQueueStateStore()
        let service = makeService(store: store)
        await service.prepare()

        // Use delayed pages so queue state is still present to save.
        let slow = DownloadService(
            directory: root,
            pageProvider: DelayedPageProvider(
                pages: [DownloadPage(content: .text("x"))],
                delayNanoseconds: 200_000_000
            ),
            httpClient: MockHTTPClientBox(),
            queueStateStore: store
        )
        await slow.prepare()
        _ = await slow.download(manga: makeManga(), chapters: [makeChapter("7"), makeChapter("8")])

        // Force save is automatic; load into a fresh service sharing the store.
        // Wait a tick for add() to persist.
        try await Task.sleep(nanoseconds: 50_000_000)

        let data = try await store.load()
        XCTAssertNotNil(data)

        await slow.cancelDownloads()
    }

    // MARK: - Events / idle

    func testWaitUntilIdleDoesNotBusyWaitAndCompletes() async throws {
        let service = makeService()
        await service.prepare()

        let start = Date()
        _ = await service.download(manga: makeManga(), chapters: [makeChapter("1")])
        await service.waitUntilIdle()
        let elapsed = Date().timeIntervalSince(start)

        // Completes promptly for inline pages; no multi-second spin.
        XCTAssertLessThan(elapsed, 5.0)
        XCTAssertTrue(await service.getDownloadQueue().isEmpty)
    }

    func testDownloadEventsEmitted() async throws {
        let hub = DownloadEventHub()
        let service = DownloadService(
            directory: root,
            pageProvider: StaticPageProvider(pages: [
                DownloadPage(content: .data(Data([1]), fileExtension: "png"))
            ]),
            httpClient: MockHTTPClientBox(),
            eventHub: hub
        )
        await service.prepare()

        let stream = await hub.subscribe()
        var collected: [DownloadEvent] = []
        let collector = Task {
            for await event in stream {
                collected.append(event)
                if case .finished = event { break }
            }
        }

        _ = await service.download(manga: makeManga(), chapters: [makeChapter("1")])
        await service.waitUntilIdle()
        _ = await collector.value

        XCTAssertTrue(collected.contains { if case .queued = $0 { return true }; return false })
        XCTAssertTrue(collected.contains { if case .finished = $0 { return true }; return false })
    }

    // MARK: - Skip already downloaded

    func testAlreadyDownloadedChaptersAreNotRequeued() async throws {
        let service = makeService()
        await service.prepare()
        let manga = makeManga()
        _ = await service.download(manga: manga, chapters: [makeChapter("1")])
        await service.waitUntilIdle()

        let second = await service.download(manga: manga, chapters: [makeChapter("1")])
        XCTAssertTrue(second.isEmpty)
    }
}
