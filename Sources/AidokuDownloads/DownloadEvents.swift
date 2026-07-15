//
//  DownloadEvents.swift
//  AidokuDownloads
//

import AidokuDomain
import Foundation

/// Fan-out publisher for download lifecycle events (`AsyncStream`, not NotificationCenter).
public actor DownloadEventHub {
    private var continuations: [UUID: AsyncStream<DownloadEvent>.Continuation] = [:]

    public init() {}

    /// Subscribe to download events. Cancel the consuming task to unsubscribe.
    public func subscribe() -> AsyncStream<DownloadEvent> {
        let id = UUID()
        return AsyncStream { continuation in
            continuations[id] = continuation
            continuation.onTermination = { [weak self] _ in
                Task { await self?.remove(id) }
            }
        }
    }

    public func publish(_ event: DownloadEvent) {
        // Snapshot values so fan-out is stable if a yield triggers unsubscribe.
        for continuation in Array(continuations.values) {
            continuation.yield(event)
        }
    }

    private func remove(_ id: UUID) {
        continuations[id] = nil
    }
}
