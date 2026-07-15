//
//  AppEventBus.swift
//  AidokuDomain
//

import Foundation

/// Actor-owned pub/sub bus for cross-service UI updates.
public actor AppEventBus {
    private var continuations: [UUID: AsyncStream<AppEvent>.Continuation] = [:]

    public init() {}

    /// Subscribe to all app events. Callers should cancel the task when done.
    public func subscribe() -> AsyncStream<AppEvent> {
        let id = UUID()
        return AsyncStream { continuation in
            continuations[id] = continuation
            continuation.onTermination = { [weak self] _ in
                Task { await self?.remove(id) }
            }
        }
    }

    public func publish(_ event: AppEvent) {
        for continuation in continuations.values {
            continuation.yield(event)
        }
    }

    private func remove(_ id: UUID) {
        continuations[id] = nil
    }
}
