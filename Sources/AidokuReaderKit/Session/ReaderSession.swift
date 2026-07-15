//
//  ReaderSession.swift
//  AidokuReaderKit
//
//  Actor-owned reading session: page load, progress, completion, adjacent chapters.
//

import AidokuDomain
import Foundation

/// Snapshot of session state safe to copy out of the actor.
public struct ReaderSessionSnapshot: Sendable, Hashable {
    public var mangaID: MangaID
    public var chapter: ChapterDTO
    public var chapterList: [ChapterDTO]
    public var pages: [ReaderPage]
    public var currentPage: Int
    public var currentPosition: Double?
    public var totalPages: Int
    public var completed: Bool
    public var isLoading: Bool
    public var barsHidden: Bool
    public var configuration: ReaderConfiguration
    public var chaptersToMark: [ChapterDTO]

    public init(
        mangaID: MangaID,
        chapter: ChapterDTO,
        chapterList: [ChapterDTO] = [],
        pages: [ReaderPage] = [],
        currentPage: Int = 1,
        currentPosition: Double? = nil,
        totalPages: Int = 0,
        completed: Bool = false,
        isLoading: Bool = false,
        barsHidden: Bool = false,
        configuration: ReaderConfiguration = .default,
        chaptersToMark: [ChapterDTO] = []
    ) {
        self.mangaID = mangaID
        self.chapter = chapter
        self.chapterList = chapterList
        self.pages = pages
        self.currentPage = currentPage
        self.currentPosition = currentPosition
        self.totalPages = totalPages
        self.completed = completed
        self.isLoading = isLoading
        self.barsHidden = barsHidden
        self.configuration = configuration
        self.chaptersToMark = chaptersToMark
    }
}

/// Progress report handed to host persistence (history DB).
public struct ReaderProgressReport: Sendable, Hashable {
    public var chapterID: ChapterID
    public var page: Int
    public var totalPages: Int
    public var position: Double?
    public var completed: Bool
    public var chaptersToMark: [ChapterDTO]

    public init(
        chapterID: ChapterID,
        page: Int,
        totalPages: Int,
        position: Double? = nil,
        completed: Bool = false,
        chaptersToMark: [ChapterDTO] = []
    ) {
        self.chapterID = chapterID
        self.page = page
        self.totalPages = totalPages
        self.position = position
        self.completed = completed
        self.chaptersToMark = chaptersToMark
    }
}

/// Actor that owns mutable reading state and talks only to a `PageLoader`.
public actor ReaderSession {
    private let pageLoader: any PageLoader
    private var mangaID: MangaID
    private var chapter: ChapterDTO
    private var chapterList: [ChapterDTO]
    private var pages: [ReaderPage] = []
    private var currentPage: Int = 1
    private var currentPosition: Double?
    private var completed: Bool = false
    private var isLoading: Bool = false
    private var barsHidden: Bool = false
    private var configuration: ReaderConfiguration
    private var chaptersToMark: [ChapterDTO] = []

    private var preloadedChapterID: ChapterID?
    private var preloadedPages: [ReaderPage] = []

    private var loadTask: Task<Void, Never>?
    private var eventContinuations: [UUID: AsyncStream<ReaderEvent>.Continuation] = [:]

    /// Optional filter for locked/downloaded chapters. Defaults to unlocked only.
    private var isReadable: @Sendable (ChapterDTO) -> Bool

    public init(
        mangaID: MangaID,
        chapter: ChapterDTO,
        chapterList: [ChapterDTO] = [],
        pageLoader: any PageLoader,
        configuration: ReaderConfiguration = .default,
        isReadable: @escaping @Sendable (ChapterDTO) -> Bool = { !$0.locked }
    ) {
        self.mangaID = mangaID
        self.chapter = chapter
        self.chapterList = chapterList
        self.pageLoader = pageLoader
        self.configuration = configuration
        self.isReadable = isReadable
        self.chaptersToMark = [chapter]
    }

    // MARK: - Events

    public func events() -> AsyncStream<ReaderEvent> {
        let id = UUID()
        return AsyncStream { continuation in
            eventContinuations[id] = continuation
            continuation.onTermination = { [weak self] _ in
                Task { await self?.removeContinuation(id) }
            }
        }
    }

    private func removeContinuation(_ id: UUID) {
        eventContinuations[id] = nil
    }

    private func emit(_ event: ReaderEvent) {
        for continuation in eventContinuations.values {
            continuation.yield(event)
        }
    }

    // MARK: - Snapshot

    public func snapshot() -> ReaderSessionSnapshot {
        ReaderSessionSnapshot(
            mangaID: mangaID,
            chapter: chapter,
            chapterList: chapterList,
            pages: pages,
            currentPage: currentPage,
            currentPosition: currentPosition,
            totalPages: pages.filter(\.isContentPage).count,
            completed: completed,
            isLoading: isLoading,
            barsHidden: barsHidden,
            configuration: configuration,
            chaptersToMark: chaptersToMark
        )
    }

    public func progressReport() -> ReaderProgressReport {
        let total = pages.filter(\.isContentPage).count
        return ReaderProgressReport(
            chapterID: chapter.id,
            page: currentPage,
            totalPages: total,
            position: currentPosition,
            completed: completed,
            chaptersToMark: chaptersToMark
        )
    }

    // MARK: - Configuration

    public func updateConfiguration(_ configuration: ReaderConfiguration) {
        self.configuration = configuration
        emit(.configurationChanged(configuration))
    }

    public func setChapterList(_ list: [ChapterDTO]) {
        chapterList = list
    }

    // MARK: - Load

    /// Load pages for a chapter, optionally starting at a saved page.
    /// Pass `startPage <= 0` to start at page 1 (or restore host-supplied progress separately).
    public func loadChapter(_ chapter: ChapterDTO, startPage: Int = 1) async {
        loadTask?.cancel()

        let previousID = self.chapter.id
        if previousID != chapter.id {
            emit(.chapterWillChange(from: previousID, to: chapter.id))
        }

        self.chapter = chapter
        self.chaptersToMark = [chapter]
        self.completed = false
        self.currentPosition = nil
        emit(.chapterChanged(chapter))

        // Use preloaded pages if available.
        if preloadedChapterID == chapter.id, !preloadedPages.isEmpty {
            pages = preloadedPages
            preloadedPages = []
            preloadedChapterID = nil
            applyStartPage(startPage)
            emit(.pagesLoaded(chapter: chapter.id, pages: pages))
            emit(.pageChanged(page: currentPage, position: currentPosition, totalPages: contentPageCount))
            return
        }

        isLoading = true
        emit(.loadingChanged(true))

        let chapterID = chapter.id
        loadTask = Task { [pageLoader] in
            do {
                let loaded = try await pageLoader.loadPages(for: chapterID)
                guard !Task.isCancelled else {
                    await self.finishLoadCancelled()
                    return
                }
                await self.finishLoad(pages: loaded, startPage: startPage)
            } catch is CancellationError {
                await self.finishLoadCancelled()
            } catch let error as PageLoaderError {
                switch error {
                case .emptyChapter:
                    await self.finishLoad(pages: [], startPage: startPage)
                case .cancelled:
                    await self.finishLoadCancelled()
                default:
                    await self.finishLoadFailed(chapterID: chapterID, error: error)
                }
            } catch {
                await self.finishLoadFailed(chapterID: chapterID, error: error)
            }
        }
        await loadTask?.value
    }

    private func finishLoad(pages loaded: [ReaderPage], startPage: Int) {
        pages = loaded
        isLoading = false
        emit(.loadingChanged(false))

        if loaded.isEmpty {
            emit(.error(.emptyPages(chapter.id)))
            return
        }

        applyStartPage(startPage)
        emit(.pagesLoaded(chapter: chapter.id, pages: pages))
        emit(.pageChanged(page: currentPage, position: currentPosition, totalPages: contentPageCount))
    }

    private func finishLoadFailed(chapterID: ChapterID, error: Error) {
        isLoading = false
        emit(.loadingChanged(false))
        emit(.error(.loadFailed(chapterID, message: String(describing: error))))
    }

    private func finishLoadCancelled() {
        isLoading = false
        emit(.loadingChanged(false))
        emit(.error(.cancelled))
    }

    private func applyStartPage(_ startPage: Int) {
        let total = contentPageCount
        if startPage <= 0 || total == 0 {
            currentPage = 1
        } else {
            currentPage = min(max(startPage, 1), total)
        }
    }

    private var contentPageCount: Int {
        pages.filter(\.isContentPage).count
    }

    // MARK: - Progress

    public func setCurrentPage(_ page: Int, position: Double? = nil) {
        let total = contentPageCount
        guard total > 0 else { return }
        let clamped = min(max(page, 1), total)
        currentPage = clamped
        currentPosition = position
        emit(.pageChanged(page: clamped, position: position, totalPages: total))

        if clamped >= total {
            markCompleted()
        }
    }

    public func setCurrentPages(_ range: ClosedRange<Int>) {
        setCurrentPage(range.lowerBound, position: nil)
        if range.upperBound >= contentPageCount {
            markCompleted()
        }
    }

    public func markCompleted() {
        guard !completed else { return }
        completed = true
        emit(.chapterCompleted(chapter.id))
    }

    public func saveProgress() {
        emit(
            .progressSaved(
                chapter: chapter.id,
                page: currentPage,
                position: currentPosition
            )
        )
    }

    // MARK: - Adjacent chapters

    public func nextChapter() -> ChapterDTO? {
        let result = ChapterNavigator.nextChapter(
            in: chapterList,
            current: chapter,
            policy: ChapterNavigationPolicy(configuration: configuration),
            isReadable: isReadable
        )
        chaptersToMark.append(contentsOf: result.chaptersToMark)
        return result.chapter
    }

    public func previousChapter() -> ChapterDTO? {
        let result = ChapterNavigator.previousChapter(
            in: chapterList,
            current: chapter,
            policy: ChapterNavigationPolicy(configuration: configuration),
            isReadable: isReadable
        )
        chaptersToMark.append(contentsOf: result.chaptersToMark)
        return result.chapter
    }

    public func openNextChapter() async {
        guard let next = nextChapter() else {
            emit(.error(.noAdjacentChapter))
            return
        }
        await loadChapter(next, startPage: 1)
    }

    public func openPreviousChapter() async {
        guard let previous = previousChapter() else {
            emit(.error(.noAdjacentChapter))
            return
        }
        // Start near the end when going backwards.
        await loadChapter(previous, startPage: Int.max)
    }

    // MARK: - Preload

    public func preloadAdjacent() async {
        guard let next = nextChapter() else { return }
        let chapterID = next.id
        do {
            let loaded = try await pageLoader.preloadPages(for: chapterID)
            preloadedChapterID = chapterID
            preloadedPages = loaded
            emit(.preloadFinished(chapter: chapterID, pages: loaded))
        } catch {
            // Preload failures are non-fatal.
        }
    }

    // MARK: - Navigation helpers

    public func moveLeft() {
        switch configuration.direction {
        case .rightToLeft:
            advancePage(+1)
        case .leftToRight, .vertical:
            advancePage(-1)
        }
    }

    public func moveRight() {
        switch configuration.direction {
        case .rightToLeft:
            advancePage(-1)
        case .leftToRight, .vertical:
            advancePage(+1)
        }
    }

    private func advancePage(_ delta: Int) {
        let total = contentPageCount
        guard total > 0 else { return }
        let target = currentPage + delta
        if target < 1 {
            Task { await openPreviousChapter() }
        } else if target > total {
            Task { await openNextChapter() }
        } else {
            setCurrentPage(target)
        }
    }

    // MARK: - Bars

    public func setBarsHidden(_ hidden: Bool) {
        guard barsHidden != hidden else { return }
        barsHidden = hidden
        emit(.barsVisibilityChanged(hidden: hidden))
    }

    public func toggleBars() {
        setBarsHidden(!barsHidden)
    }

    // MARK: - Commands

    public func handle(_ command: ReaderCommand) async {
        switch command {
        case .loadChapter(let chapter, let startPage):
            await loadChapter(chapter, startPage: startPage)
        case .goToPage(let page, _):
            setCurrentPage(page)
        case .moveLeft:
            moveLeft()
        case .moveRight:
            moveRight()
        case .setProgress(let page, let position):
            setCurrentPage(page, position: position)
        case .markCompleted:
            markCompleted()
        case .setBarsHidden(let hidden):
            setBarsHidden(hidden)
        case .toggleBars:
            toggleBars()
        case .updateConfiguration(let configuration):
            updateConfiguration(configuration)
        case .preloadAdjacent:
            await preloadAdjacent()
        case .endSession:
            loadTask?.cancel()
            saveProgress()
            emit(.sessionEnded)
            for continuation in eventContinuations.values {
                continuation.finish()
            }
            eventContinuations.removeAll()
        }
    }
}
