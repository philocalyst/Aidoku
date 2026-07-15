//
//  ReaderEvent.swift
//  AidokuReaderKit
//

import AidokuDomain
import Foundation

/// Events emitted by `ReaderSession` and consumed by UI / pure view models.
public enum ReaderEvent: Sendable, Hashable {
    case loadingChanged(Bool)
    case pagesLoaded(chapter: ChapterID, pages: [ReaderPage])
    case pageChanged(page: Int, position: Double?, totalPages: Int)
    case chapterWillChange(from: ChapterID, to: ChapterID)
    case chapterChanged(ChapterDTO)
    case chapterCompleted(ChapterID)
    case progressSaved(chapter: ChapterID, page: Int, position: Double?)
    case barsVisibilityChanged(hidden: Bool)
    case configurationChanged(ReaderConfiguration)
    case preloadFinished(chapter: ChapterID, pages: [ReaderPage])
    case error(ReaderSessionError)
    case sessionEnded
}

public enum ReaderSessionError: Error, Sendable, Hashable {
    case loadFailed(ChapterID, message: String)
    case emptyPages(ChapterID)
    case noAdjacentChapter
    case invalidPageIndex(Int)
    case cancelled
}

/// Imperative intents the UI (or shortcuts) can send into the session / view model.
public enum ReaderCommand: Sendable, Hashable {
    case loadChapter(ChapterDTO, startPage: Int)
    case goToPage(Int, animated: Bool)
    case moveLeft
    case moveRight
    case setProgress(page: Int, position: Double?)
    case markCompleted
    case setBarsHidden(Bool)
    case toggleBars
    case updateConfiguration(ReaderConfiguration)
    case preloadAdjacent
    case endSession
}

/// Navigation action produced by pure logic (tap zones / keyboard).
public enum ReaderNavigationAction: Sendable, Hashable {
    case previousPage
    case nextPage
    case previousChapter
    case nextChapter
    case toggleBars
    case goToPage(Int)
}
