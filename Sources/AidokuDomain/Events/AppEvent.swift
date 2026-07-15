//
//  AppEvent.swift
//  AidokuDomain
//
//  Cross-layer event bus payload (replaces NotificationCenter for app logic).
//

public enum DownloadEvent: Sendable, Hashable {
    case queued(ChapterID)
    case progressed(ChapterID, completed: Int, total: Int)
    case finished(ChapterID)
    case cancelled(ChapterID)
    case failed(ChapterID, message: String)
    case paused
    case resumed
}

public enum TrackerEvent: Sendable, Hashable {
    case linked(MangaID)
    case updated(MangaID)
    case loggedIn(trackerID: String)
    case loggedOut(trackerID: String)
}

public enum AppEvent: Sendable, Hashable {
    case libraryChanged
    case historyChanged(MangaID?)
    case sourcesChanged
    case categoriesChanged
    case download(DownloadEvent)
    case tracker(TrackerEvent)
    case backupListChanged
}
