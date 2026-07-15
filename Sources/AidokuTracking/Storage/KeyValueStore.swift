//
//  KeyValueStore.swift
//  AidokuTracking
//

import Foundation

/// Lightweight key-value store (UserDefaults-backed in production).
public protocol KeyValueStore: Sendable {
    func string(forKey key: String) async -> String?
    func setString(_ value: String?, forKey key: String) async
    func data(forKey key: String) async -> Data?
    func setData(_ value: Data?, forKey key: String) async
    func bool(forKey key: String) async -> Bool
    func setBool(_ value: Bool, forKey key: String) async
    func integer(forKey key: String) async -> Int
    func setInteger(_ value: Int, forKey key: String) async
    func stringArray(forKey key: String) async -> [String]?
    func remove(forKey key: String) async
}

/// In-memory store for tests and non-Apple platforms.
public actor InMemoryKeyValueStore: KeyValueStore {
    private var strings: [String: String] = [:]
    private var datas: [String: Data] = [:]
    private var bools: [String: Bool] = [:]
    private var ints: [String: Int] = [:]
    private var arrays: [String: [String]] = [:]

    public init() {}

    public func string(forKey key: String) async -> String? { strings[key] }
    public func setString(_ value: String?, forKey key: String) async {
        if let value { strings[key] = value } else { strings.removeValue(forKey: key) }
    }

    public func data(forKey key: String) async -> Data? { datas[key] }
    public func setData(_ value: Data?, forKey key: String) async {
        if let value { datas[key] = value } else { datas.removeValue(forKey: key) }
    }

    public func bool(forKey key: String) async -> Bool { bools[key] ?? false }
    public func setBool(_ value: Bool, forKey key: String) async { bools[key] = value }

    public func integer(forKey key: String) async -> Int { ints[key] ?? 0 }
    public func setInteger(_ value: Int, forKey key: String) async { ints[key] = value }

    public func stringArray(forKey key: String) async -> [String]? { arrays[key] }

    public func remove(forKey key: String) async {
        strings.removeValue(forKey: key)
        datas.removeValue(forKey: key)
        bools.removeValue(forKey: key)
        ints.removeValue(forKey: key)
        arrays.removeValue(forKey: key)
    }
}

#if canImport(Foundation) && !os(Linux)
/// UserDefaults-backed store for Apple platforms.
public final class UserDefaultsKeyValueStore: KeyValueStore, @unchecked Sendable {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func string(forKey key: String) async -> String? {
        defaults.string(forKey: key)
    }

    public func setString(_ value: String?, forKey key: String) async {
        defaults.set(value, forKey: key)
    }

    public func data(forKey key: String) async -> Data? {
        defaults.data(forKey: key)
    }

    public func setData(_ value: Data?, forKey key: String) async {
        defaults.set(value, forKey: key)
    }

    public func bool(forKey key: String) async -> Bool {
        defaults.bool(forKey: key)
    }

    public func setBool(_ value: Bool, forKey key: String) async {
        defaults.set(value, forKey: key)
    }

    public func integer(forKey key: String) async -> Int {
        defaults.integer(forKey: key)
    }

    public func setInteger(_ value: Int, forKey key: String) async {
        defaults.set(value, forKey: key)
    }

    public func stringArray(forKey key: String) async -> [String]? {
        defaults.stringArray(forKey: key)
    }

    public func remove(forKey key: String) async {
        defaults.removeObject(forKey: key)
    }
}
#endif
