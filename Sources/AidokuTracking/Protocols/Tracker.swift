//
//  Tracker.swift
//  AidokuTracking
//

import Foundation

/// Protocol for a title tracking service implementation.
public protocol Tracker: Sendable {
    /// Unique identification string.
    var id: String { get }
    /// Display title of the tracker.
    var name: String { get }
    /// Asset catalog image name for the tracker icon (no UIImage).
    var iconName: String? { get }

    /// Whether the tracker is currently logged in.
    var isLoggedIn: Bool { get async }

    /// Configurable fields / score options.
    func getTrackerInfo() async throws -> TrackerInfo

    /// Option list value for a score (option-list score types).
    func option(for score: Int, options: [(String, Int)]) async -> String?

    /// Register a newly linked title. Returns a new track id if it changes.
    func register(
        trackId: String,
        highestChapterRead: Float?,
        earliestReadDate: Date?
    ) async throws -> String?

    /// Push a state update to the remote tracker.
    func update(trackId: String, update: TrackUpdate) async throws

    /// Fetch current remote state.
    func getState(trackId: String) async throws -> TrackState

    /// Web URL for the tracked title, if available.
    func getUrl(trackId: String) async -> URL?

    /// Search by manga metadata.
    func search(for manga: TrackableManga, includeNsfw: Bool) async throws -> [TrackSearchItem]

    /// Search by free-form title string.
    func search(title: String, includeNsfw: Bool) async throws -> [TrackSearchItem]

    /// Whether this tracker can be linked to the given manga.
    func canRegister(sourceKey: String, mangaKey: String) async -> Bool

    /// Log out / clear credentials.
    func logout() async throws
}

extension Tracker {
    public func option(for score: Int, options: [(String, Int)]) async -> String? {
        options.first { $0.1 == score }?.0
    }

    public func canRegister(sourceKey: String, mangaKey: String) async -> Bool {
        await isLoggedIn
    }
}
