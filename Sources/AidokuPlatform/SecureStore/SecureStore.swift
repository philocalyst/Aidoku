//
//  SecureStore.swift
//  AidokuPlatform
//
//  Keychain on Apple platforms; encrypted-file fallback elsewhere.
//

import Foundation

/// Key-value secret storage (tokens, PIN hashes, credentials).
public protocol SecureStore: Sendable {
    func data(forKey key: String) async throws -> Data?
    func setData(_ data: Data?, forKey key: String) async throws
    func removeValue(forKey key: String) async throws
    func contains(_ key: String) async throws -> Bool
    func removeAll() async throws
}

public extension SecureStore {
    func string(forKey key: String) async throws -> String? {
        guard let data = try await data(forKey: key) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    func setString(_ value: String?, forKey key: String) async throws {
        try await setData(value.map { Data($0.utf8) }, forKey: key)
    }
}
