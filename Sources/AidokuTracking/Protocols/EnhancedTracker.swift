//
//  EnhancedTracker.swift
//  AidokuTracking
//

/// Tracker that auto-registers and tracks supported series (typically self-hosted sources).
public protocol EnhancedTracker: Tracker {
    /// Remove all track items belonging to a source instance.
    func removeTrackItems(sourceKey: String) async throws
}

extension EnhancedTracker {
    public func search(title: String, includeNsfw: Bool) async throws -> [TrackSearchItem] {
        // Enhanced trackers match by series identity, not free-text search.
        []
    }
}
