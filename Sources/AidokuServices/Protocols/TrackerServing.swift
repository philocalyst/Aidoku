//
//  TrackerServing.swift
//  AidokuServices
//

import AidokuDomain
import Foundation

/// External tracker linking and progress sync facade.
public protocol TrackerServing: Sendable {
    func links(for manga: MangaID) async throws -> [TrackerLink]
    func link(manga: MangaID, to link: TrackerLink) async throws
    func unlink(manga: MangaID, trackerID: String) async throws
    func setChapterProgress(manga: MangaID, chapter: Float?, volume: Int?) async throws
    func isLoggedIn(trackerID: String) async -> Bool
}
