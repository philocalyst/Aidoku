//
//  QueueStateStore.swift
//  AidokuDownloads
//

import Foundation

/// Persistence for the serialized download queue (`[sourceKey: [Download]]`).
public protocol QueueStateStore: Sendable {
    func save(_ data: Data) async throws
    func load() async throws -> Data?
    func clear() async throws
}

/// In-memory store (tests / ephemeral sessions).
public actor InMemoryQueueStateStore: QueueStateStore {
    private var data: Data?

    public init(data: Data? = nil) {
        self.data = data
    }

    public func save(_ data: Data) async throws {
        self.data = data
    }

    public func load() async throws -> Data? {
        data
    }

    public func clear() async throws {
        data = nil
    }
}

/// File-backed store written under a given URL.
public actor FileQueueStateStore: QueueStateStore {
    private let url: URL

    public init(url: URL) {
        self.url = url
    }

    public func save(_ data: Data) async throws {
        let parent = url.deletingLastPathComponent()
        if !parent.downloads_exists {
            parent.downloads_createDirectory()
        }
        try data.write(to: url, options: .atomic)
    }

    public func load() async throws -> Data? {
        guard url.downloads_exists else { return nil }
        return try Data(contentsOf: url)
    }

    public func clear() async throws {
        if url.downloads_exists {
            try FileManager.default.removeItem(at: url)
        }
    }
}

/// UserDefaults-backed store matching the legacy key `Data.downloadQueueState`.
public actor UserDefaultsQueueStateStore: QueueStateStore {
    public static let defaultKey = "Data.downloadQueueState"

    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults = .standard, key: String = UserDefaultsQueueStateStore.defaultKey) {
        self.defaults = defaults
        self.key = key
    }

    public func save(_ data: Data) async throws {
        defaults.set(data, forKey: key)
    }

    public func load() async throws -> Data? {
        defaults.data(forKey: key)
    }

    public func clear() async throws {
        defaults.removeObject(forKey: key)
    }
}
