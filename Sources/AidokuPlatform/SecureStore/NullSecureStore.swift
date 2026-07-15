//
//  NullSecureStore.swift
//  AidokuPlatform
//

import Foundation

/// In-memory secure store for tests and headless runs.
public actor NullSecureStore: SecureStore {
    private var storage: [String: Data] = [:]

    public init() {}

    public func data(forKey key: String) async throws -> Data? {
        storage[key]
    }

    public func setData(_ data: Data?, forKey key: String) async throws {
        if let data {
            storage[key] = data
        } else {
            storage.removeValue(forKey: key)
        }
    }

    public func removeValue(forKey key: String) async throws {
        storage.removeValue(forKey: key)
    }

    public func contains(_ key: String) async throws -> Bool {
        storage[key] != nil
    }

    public func removeAll() async throws {
        storage.removeAll()
    }
}
