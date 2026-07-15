//
//  SettingsStore.swift
//  AidokuSources
//
//  File-backed key-value settings (replaces UserDefaults for cross-platform).
//

import Foundation

public protocol SettingsStore: Sendable {
    func getString(_ key: String) async -> String?
    func getBool(_ key: String) async -> Bool?
    func getDouble(_ key: String) async -> Double?
    func getInt(_ key: String) async -> Int?
    func getStringArray(_ key: String) async -> [String]?
    func getData(_ key: String) async -> Data?

    func set(_ value: String?, forKey key: String) async
    func set(_ value: Bool?, forKey key: String) async
    func set(_ value: Double?, forKey key: String) async
    func set(_ value: Int?, forKey key: String) async
    func set(_ value: [String]?, forKey key: String) async
    func set(_ value: Data?, forKey key: String) async

    func removeObject(forKey key: String) async
    func removeObjects(withPrefix prefix: String) async
    func allKeys() async -> [String]
    func registerDefaults(_ defaults: [String: SettingsValue]) async
}

public enum SettingsValue: Codable, Sendable, Hashable {
    case string(String)
    case bool(Bool)
    case double(Double)
    case int(Int)
    case stringArray([String])
    case data(Data)
    case null

    public var stringValue: String? {
        if case let .string(v) = self { return v }
        return nil
    }

    public var boolValue: Bool? {
        if case let .bool(v) = self { return v }
        return nil
    }

    public var doubleValue: Double? {
        switch self {
        case let .double(v): v
        case let .int(v): Double(v)
        default: nil
        }
    }

    public var intValue: Int? {
        switch self {
        case let .int(v): v
        case let .double(v): Int(v)
        default: nil
        }
    }

    public var stringArrayValue: [String]? {
        if case let .stringArray(v) = self { return v }
        return nil
    }

    public var dataValue: Data? {
        if case let .data(v) = self { return v }
        return nil
    }
}

/// Actor-isolated JSON file store.
public actor FileSettingsStore: SettingsStore {
    private var values: [String: SettingsValue] = [:]
    private var defaults: [String: SettingsValue] = [:]
    private let fileURL: URL
    private var loaded = false

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    public init(directory: URL, fileName: String = "settings.json") {
        self.fileURL = directory.appendingPathComponent(fileName)
    }

    private func ensureLoaded() {
        guard !loaded else { return }
        loaded = true
        fileURL.deletingLastPathComponent().createDirectory()
        guard
            let data = try? Data(contentsOf: fileURL),
            let decoded = try? JSONDecoder().decode([String: SettingsValue].self, from: data)
        else { return }
        values = decoded
    }

    private func persist() {
        fileURL.deletingLastPathComponent().createDirectory()
        guard let data = try? JSONEncoder().encode(values) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    private func resolved(_ key: String) -> SettingsValue? {
        ensureLoaded()
        return values[key] ?? defaults[key]
    }

    public func getString(_ key: String) async -> String? { resolved(key)?.stringValue }
    public func getBool(_ key: String) async -> Bool? { resolved(key)?.boolValue }
    public func getDouble(_ key: String) async -> Double? { resolved(key)?.doubleValue }
    public func getInt(_ key: String) async -> Int? { resolved(key)?.intValue }
    public func getStringArray(_ key: String) async -> [String]? { resolved(key)?.stringArrayValue }
    public func getData(_ key: String) async -> Data? { resolved(key)?.dataValue }

    public func set(_ value: String?, forKey key: String) async {
        ensureLoaded()
        if let value { values[key] = .string(value) } else { values[key] = nil }
        persist()
    }

    public func set(_ value: Bool?, forKey key: String) async {
        ensureLoaded()
        if let value { values[key] = .bool(value) } else { values[key] = nil }
        persist()
    }

    public func set(_ value: Double?, forKey key: String) async {
        ensureLoaded()
        if let value { values[key] = .double(value) } else { values[key] = nil }
        persist()
    }

    public func set(_ value: Int?, forKey key: String) async {
        ensureLoaded()
        if let value { values[key] = .int(value) } else { values[key] = nil }
        persist()
    }

    public func set(_ value: [String]?, forKey key: String) async {
        ensureLoaded()
        if let value { values[key] = .stringArray(value) } else { values[key] = nil }
        persist()
    }

    public func set(_ value: Data?, forKey key: String) async {
        ensureLoaded()
        if let value { values[key] = .data(value) } else { values[key] = nil }
        persist()
    }

    public func removeObject(forKey key: String) async {
        ensureLoaded()
        values[key] = nil
        persist()
    }

    public func removeObjects(withPrefix prefix: String) async {
        ensureLoaded()
        for key in values.keys where key.hasPrefix(prefix) {
            values[key] = nil
        }
        persist()
    }

    public func allKeys() async -> [String] {
        ensureLoaded()
        return Array(Set(values.keys).union(defaults.keys))
    }

    public func registerDefaults(_ newDefaults: [String: SettingsValue]) async {
        ensureLoaded()
        for (key, value) in newDefaults {
            defaults[key] = value
        }
    }

    /// Test helper: in-memory only (empty file path still used for API).
    public static func inMemory() -> FileSettingsStore {
        FileSettingsStore(fileURL: FileManager.default.temporaryDirectory
            .appendingPathComponent("AidokuSources-settings-\(UUID().uuidString).json"))
    }
}

/// Thread-safe wrapper that erases an actor SettingsStore for injection into non-actor types.
public struct AnySettingsStore: SettingsStore {
    private let box: any SettingsStore

    public init(_ store: any SettingsStore) {
        self.box = store
    }

    public func getString(_ key: String) async -> String? { await box.getString(key) }
    public func getBool(_ key: String) async -> Bool? { await box.getBool(key) }
    public func getDouble(_ key: String) async -> Double? { await box.getDouble(key) }
    public func getInt(_ key: String) async -> Int? { await box.getInt(key) }
    public func getStringArray(_ key: String) async -> [String]? { await box.getStringArray(key) }
    public func getData(_ key: String) async -> Data? { await box.getData(key) }
    public func set(_ value: String?, forKey key: String) async { await box.set(value, forKey: key) }
    public func set(_ value: Bool?, forKey key: String) async { await box.set(value, forKey: key) }
    public func set(_ value: Double?, forKey key: String) async { await box.set(value, forKey: key) }
    public func set(_ value: Int?, forKey key: String) async { await box.set(value, forKey: key) }
    public func set(_ value: [String]?, forKey key: String) async { await box.set(value, forKey: key) }
    public func set(_ value: Data?, forKey key: String) async { await box.set(value, forKey: key) }
    public func removeObject(forKey key: String) async { await box.removeObject(forKey: key) }
    public func removeObjects(withPrefix prefix: String) async { await box.removeObjects(withPrefix: prefix) }
    public func allKeys() async -> [String] { await box.allKeys() }
    public func registerDefaults(_ defaults: [String: SettingsValue]) async { await box.registerDefaults(defaults) }
}
