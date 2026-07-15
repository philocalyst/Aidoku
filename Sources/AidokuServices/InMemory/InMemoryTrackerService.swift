//
//  InMemoryTrackerService.swift
//  AidokuServices
//

import AidokuDomain
import Foundation

public actor InMemoryTrackerService: TrackerServing {
    private var linksByManga: [MangaID: [TrackerLink]] = [:]
    private var loggedIn: Set<String>
    private let eventBus: AppEventBus

    public init(loggedInTrackerIDs: Set<String> = [], eventBus: AppEventBus) {
        self.loggedIn = loggedInTrackerIDs
        self.eventBus = eventBus
    }

    public func links(for manga: MangaID) async throws -> [TrackerLink] {
        linksByManga[manga] ?? []
    }

    public func link(manga: MangaID, to link: TrackerLink) async throws {
        var list = linksByManga[manga] ?? []
        list.removeAll { $0.trackerID == link.trackerID }
        list.append(link)
        linksByManga[manga] = list
        await eventBus.publish(.tracker(.linked(manga)))
    }

    public func unlink(manga: MangaID, trackerID: String) async throws {
        linksByManga[manga]?.removeAll { $0.trackerID == trackerID }
        await eventBus.publish(.tracker(.updated(manga)))
    }

    public func setChapterProgress(manga: MangaID, chapter: Float?, volume: Int?) async throws {
        _ = chapter
        _ = volume
        await eventBus.publish(.tracker(.updated(manga)))
    }

    public func isLoggedIn(trackerID: String) async -> Bool {
        loggedIn.contains(trackerID)
    }

    public func setLoggedIn(trackerID: String, loggedIn isLoggedIn: Bool) async {
        if isLoggedIn {
            loggedIn.insert(trackerID)
            await eventBus.publish(.tracker(.loggedIn(trackerID: trackerID)))
        } else {
            loggedIn.remove(trackerID)
            await eventBus.publish(.tracker(.loggedOut(trackerID: trackerID)))
        }
    }
}
