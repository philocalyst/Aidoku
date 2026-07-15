//
//  MemoryCache.swift
//  AidokuImages
//
//  Cost-limited LRU memory cache for decoded / processed images.
//

import Foundation

/// Thread-safe cost-limited LRU cache. `ImageLoader` owns access via actor isolation;
/// this type is also usable standalone with internal locking for tests.
public final class MemoryCache: @unchecked Sendable {
    public struct Entry: Sendable {
        public let image: ImageData
        public let cost: Int
        public let insertedAt: Date
    }

    private struct Node {
        let key: String
        var entry: Entry
    }

    private var map: [String: Node] = [:]
    private var order: [String] = [] // oldest → newest
    private let lock = NSLock()

    public private(set) var totalCost: Int = 0
    public var costLimit: Int
    public var countLimit: Int

    public init(
        costLimit: Int = 100 * 1024 * 1024,
        countLimit: Int = 1_000
    ) {
        self.costLimit = costLimit
        self.countLimit = countLimit
    }

    public var count: Int {
        lock.lock()
        defer { lock.unlock() }
        return map.count
    }

    public func value(forKey key: String) -> ImageData? {
        lock.lock()
        defer { lock.unlock() }
        guard let node = map[key] else { return nil }
        touch(key)
        return node.entry.image
    }

    public func setValue(_ image: ImageData, forKey key: String, cost: Int? = nil) {
        let resolvedCost = max(1, cost ?? image.cost)
        lock.lock()
        defer { lock.unlock() }

        if let existing = map[key] {
            totalCost -= existing.entry.cost
            map[key] = Node(
                key: key,
                entry: Entry(image: image, cost: resolvedCost, insertedAt: Date())
            )
            totalCost += resolvedCost
            touch(key)
        } else {
            map[key] = Node(
                key: key,
                entry: Entry(image: image, cost: resolvedCost, insertedAt: Date())
            )
            order.append(key)
            totalCost += resolvedCost
        }
        trim()
    }

    public func removeValue(forKey key: String) {
        lock.lock()
        defer { lock.unlock() }
        remove(key)
    }

    public func removeAll() {
        lock.lock()
        defer { lock.unlock() }
        map.removeAll(keepingCapacity: false)
        order.removeAll(keepingCapacity: false)
        totalCost = 0
    }

    /// Keys currently stored (order is oldest → newest).
    public func keys() -> [String] {
        lock.lock()
        defer { lock.unlock() }
        return order
    }

    // MARK: - Private

    private func touch(_ key: String) {
        if let idx = order.firstIndex(of: key) {
            order.remove(at: idx)
            order.append(key)
        }
    }

    private func remove(_ key: String) {
        guard let node = map.removeValue(forKey: key) else { return }
        totalCost -= node.entry.cost
        if let idx = order.firstIndex(of: key) {
            order.remove(at: idx)
        }
    }

    private func trim() {
        while totalCost > costLimit || map.count > countLimit {
            guard let oldest = order.first else { break }
            remove(oldest)
        }
        if totalCost < 0 { totalCost = 0 }
    }
}
