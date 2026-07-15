//
//  DefaultsHostImpl.swift
//  AidokuSources
//

import Foundation

/// Defaults host scoped to a source id prefix (`{sourceId}.{key}`).
public actor FileDefaultsHost: DefaultsHost {
    private let store: any SettingsStore
    private let sourceId: String

    public init(store: any SettingsStore, sourceId: String) {
        self.store = store
        self.sourceId = sourceId
    }

    private func fullKey(_ key: String) -> String {
        "\(sourceId).\(key)"
    }

    public func get(key: String) async -> SettingsValue? {
        let k = fullKey(key)
        if let s = await store.getString(k) { return .string(s) }
        if let b = await store.getBool(k) { return .bool(b) }
        if let d = await store.getDouble(k) { return .double(d) }
        if let i = await store.getInt(k) { return .int(i) }
        if let a = await store.getStringArray(k) { return .stringArray(a) }
        if let data = await store.getData(k) { return .data(data) }
        return nil
    }

    public func set(key: String, value: SettingsValue) async {
        let k = fullKey(key)
        switch value {
        case let .string(v): await store.set(v, forKey: k)
        case let .bool(v): await store.set(v, forKey: k)
        case let .double(v): await store.set(v, forKey: k)
        case let .int(v): await store.set(v, forKey: k)
        case let .stringArray(v): await store.set(v, forKey: k)
        case let .data(v): await store.set(v, forKey: k)
        case .null: await store.removeObject(forKey: k)
        }
    }

    public func remove(key: String) async {
        await store.removeObject(forKey: fullKey(key))
    }
}
