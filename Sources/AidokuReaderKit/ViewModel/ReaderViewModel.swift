//
//  ReaderViewModel.swift
//  AidokuReaderKit
//
//  Pure (Sendable) state machine for the reader. Platform UIs hold a copy,
//  apply events, and render — no UI frameworks imported here.
//

import AidokuDomain
import Foundation

/// Full pure reader UI state.
public struct ReaderViewModelState: Sendable, Hashable, Equatable {
    public var configuration: ReaderConfiguration
    public var mangaID: MangaID?
    public var mangaTitle: String?
    public var chapter: ChapterDTO?
    public var chapterList: [ChapterDTO]
    public var pages: [ReaderPage]
    public var currentPage: Int
    public var currentPosition: Double?
    public var totalPages: Int
    public var completed: Bool
    public var isLoading: Bool
    public var barsHidden: Bool
    public var isTextContent: Bool
    public var lastErrorMessage: String?
    public var toolbar: ReaderToolbarModel
    public var preloadedChapterID: ChapterID?

    public init(
        configuration: ReaderConfiguration = .default,
        mangaID: MangaID? = nil,
        mangaTitle: String? = nil,
        chapter: ChapterDTO? = nil,
        chapterList: [ChapterDTO] = [],
        pages: [ReaderPage] = [],
        currentPage: Int = 1,
        currentPosition: Double? = nil,
        totalPages: Int = 0,
        completed: Bool = false,
        isLoading: Bool = false,
        barsHidden: Bool = false,
        isTextContent: Bool = false,
        lastErrorMessage: String? = nil,
        toolbar: ReaderToolbarModel = ReaderToolbarModel(),
        preloadedChapterID: ChapterID? = nil
    ) {
        self.configuration = configuration
        self.mangaID = mangaID
        self.mangaTitle = mangaTitle
        self.chapter = chapter
        self.chapterList = chapterList
        self.pages = pages
        self.currentPage = currentPage
        self.currentPosition = currentPosition
        self.totalPages = totalPages
        self.completed = completed
        self.isLoading = isLoading
        self.barsHidden = barsHidden
        self.isTextContent = isTextContent
        self.lastErrorMessage = lastErrorMessage
        self.toolbar = toolbar
        self.preloadedChapterID = preloadedChapterID
    }

    public var readerKind: ReaderKind {
        if isTextContent {
            return configuration.textReaderKind
        }
        return configuration.readerKind
    }

    public var effectiveTapZone: TapZone? {
        configuration.effectiveTapZone(isText: isTextContent)
    }

    public var contentPages: [ReaderPage] {
        pages.filter(\.isContentPage)
    }

    public var currentContentPage: ReaderPage? {
        let content = contentPages
        guard currentPage >= 1, currentPage <= content.count else { return nil }
        return content[currentPage - 1]
    }
}

/// Pure view-model logic. Call `apply` with session events or local UI intents.
public struct ReaderViewModel: Sendable, Equatable {
    public private(set) var state: ReaderViewModelState

    public init(state: ReaderViewModelState = ReaderViewModelState()) {
        self.state = state
    }

    public init(configuration: ReaderConfiguration) {
        self.state = ReaderViewModelState(configuration: configuration)
    }

    // MARK: - Event application

    public mutating func apply(_ event: ReaderEvent) {
        switch event {
        case .loadingChanged(let loading):
            state.isLoading = loading

        case .pagesLoaded(_, let pages):
            state.pages = pages
            state.totalPages = pages.filter(\.isContentPage).count
            state.isTextContent = pages.contains(where: \.isTextPage) && pages.allSatisfy {
                $0.isTextPage || $0.isTransition
            }
            state.lastErrorMessage = nil
            refreshToolbar()

        case .pageChanged(let page, let position, let totalPages):
            state.currentPage = page
            state.currentPosition = position
            state.totalPages = totalPages
            refreshToolbar()

        case .chapterWillChange:
            break

        case .chapterChanged(let chapter):
            state.chapter = chapter
            state.completed = false
            state.currentPosition = nil
            refreshToolbar()

        case .chapterCompleted:
            state.completed = true

        case .progressSaved:
            break

        case .barsVisibilityChanged(let hidden):
            state.barsHidden = hidden
            state.toolbar.barsHidden = hidden

        case .configurationChanged(let configuration):
            state.configuration = configuration
            refreshToolbar()

        case .preloadFinished(let chapterID, _):
            state.preloadedChapterID = chapterID

        case .error(let error):
            state.lastErrorMessage = String(describing: error)
            state.isLoading = false

        case .sessionEnded:
            break
        }
    }

    public mutating func apply(snapshot: ReaderSessionSnapshot) {
        state.mangaID = snapshot.mangaID
        state.chapter = snapshot.chapter
        state.chapterList = snapshot.chapterList
        state.pages = snapshot.pages
        state.currentPage = snapshot.currentPage
        state.currentPosition = snapshot.currentPosition
        state.totalPages = snapshot.totalPages
        state.completed = snapshot.completed
        state.isLoading = snapshot.isLoading
        state.barsHidden = snapshot.barsHidden
        state.configuration = snapshot.configuration
        state.isTextContent = snapshot.pages.contains(where: \.isTextPage)
            && snapshot.pages.allSatisfy { $0.isTextPage || $0.isTransition }
        refreshToolbar()
    }

    // MARK: - Tap handling (pure)

    /// Handle a normalized (0…1) tap. Returns a navigation action for the host to execute.
    public func handleTap(at normalizedPoint: ReaderPoint) -> ReaderNavigationAction {
        let zone = state.effectiveTapZone
        let action = TapZoneHitTesting.action(
            at: normalizedPoint,
            zone: zone,
            invert: state.configuration.invertTapZones
        )
        switch action {
        case .moveLeft:
            return navigationAction(forMovingLeft: true)
        case .moveRight:
            return navigationAction(forMovingLeft: false)
        case .toggleChrome:
            return .toggleBars
        }
    }

    public func handleTap(absolutePoint: ReaderPoint, viewport: ReaderSize) -> ReaderNavigationAction {
        handleTap(at: absolutePoint.normalized(in: viewport))
    }

    /// Map a logical left/right move to page/chapter navigation based on mode.
    public func navigationAction(forMovingLeft left: Bool) -> ReaderNavigationAction {
        // left means "previous in reading order" after invert has been applied.
        // For RTL, "move left" on the UI advances forward through the manga.
        let advance: Bool
        switch state.configuration.direction {
        case .rightToLeft:
            advance = left
        case .leftToRight, .vertical:
            advance = !left
        }

        if advance {
            if state.currentPage >= state.totalPages && state.totalPages > 0 {
                return .nextChapter
            }
            return .nextPage
        } else {
            if state.currentPage <= 1 {
                return .previousChapter
            }
            return .previousPage
        }
    }

    // MARK: - Slider

    public func page(forSliderValue value: Double) -> Int {
        ReaderToolbarModel.page(
            forSliderValue: value,
            total: state.totalPages,
            direction: state.toolbar.sliderDirection
        )
    }

    public mutating func setLocalPage(_ page: Int, position: Double? = nil) {
        let total = max(state.totalPages, 1)
        state.currentPage = min(max(page, 1), total)
        state.currentPosition = position
        if state.currentPage >= state.totalPages && state.totalPages > 0 {
            state.completed = true
        }
        refreshToolbar()
    }

    public mutating func setBarsHidden(_ hidden: Bool) {
        state.barsHidden = hidden
        state.toolbar.barsHidden = hidden
    }

    public mutating func toggleBars() {
        setBarsHidden(!state.barsHidden)
    }

    public mutating func updateConfiguration(_ configuration: ReaderConfiguration) {
        state.configuration = configuration
        refreshToolbar()
    }

    // MARK: - Page index helpers

    /// Convert a 1-based content page to an index into the full `pages` array
    /// (which may include transition pages).
    public func displayIndex(forContentPage page: Int) -> Int? {
        var contentCount = 0
        for (idx, p) in state.pages.enumerated() {
            if p.isContentPage {
                contentCount += 1
                if contentCount == page { return idx }
            }
        }
        return nil
    }

    /// Whether double-page layout is active for a viewport.
    public func usesDoublePages(viewport: ReaderSize) -> Bool {
        state.configuration.usesDoublePages(viewport: viewport)
    }

    // MARK: - Private

    private mutating func refreshToolbar() {
        let chapter = state.chapter
        let volume: String? = {
            guard let chapter else { return nil }
            if chapter.chapterNumber != nil, let volumeNum = chapter.volumeNumber {
                return String(format: "Vol. %g", volumeNum)
            }
            return nil
        }()
        let title: String = {
            guard let chapter else { return "" }
            if let chapterNum = chapter.chapterNumber {
                return String(format: "Ch. %g", chapterNum)
            }
            if let volumeNum = chapter.volumeNumber {
                return String(format: "Vol. %g", volumeNum)
            }
            return chapter.title ?? ""
        }()

        state.toolbar = ReaderToolbarModel(
            currentPage: state.currentPage,
            totalPages: state.totalPages,
            sliderDirection: ReaderSliderDirection(direction: state.configuration.direction),
            barsHidden: state.barsHidden,
            chapterTitle: title,
            volumeLabel: volume,
            mangaTitle: state.mangaTitle,
            isIncognito: state.toolbar.isIncognito
        )
    }
}

// MARK: - Command mapping

public extension ReaderViewModel {
    /// Map a navigation action into a session command.
    func command(for action: ReaderNavigationAction) -> ReaderCommand? {
        switch action {
        case .previousPage:
            return .goToPage(max(1, state.currentPage - 1), animated: state.configuration.animatePageTransitions)
        case .nextPage:
            return .goToPage(min(max(state.totalPages, 1), state.currentPage + 1), animated: state.configuration.animatePageTransitions)
        case .previousChapter:
            // Session resolves adjacency; host should call openPreviousChapter.
            return .moveLeft
        case .nextChapter:
            return .moveRight
        case .toggleBars:
            return .toggleBars
        case .goToPage(let page):
            return .goToPage(page, animated: state.configuration.animatePageTransitions)
        }
    }
}
