//
//  SettingDescriptor.swift
//  AidokuAppUI
//

import Foundation
import SwiftCrossUI

/// Declarative setting model that drives Settings UI without AidokuRunner.
public struct SettingDescriptor: Identifiable, Hashable, Sendable {
    public var id: String
    public var key: String
    public var title: String
    public var subtitle: String?
    public var value: SettingValue
    public var requires: String?
    public var requiresFalse: String?
    public var iconSystemName: String?
    public var iconColorName: String?

    public init(
        key: String = "",
        title: String = "",
        subtitle: String? = nil,
        value: SettingValue,
        requires: String? = nil,
        requiresFalse: String? = nil,
        iconSystemName: String? = nil,
        iconColorName: String? = nil
    ) {
        self.key = key
        self.title = title
        self.subtitle = subtitle
        self.value = value
        self.requires = requires
        self.requiresFalse = requiresFalse
        self.iconSystemName = iconSystemName
        self.iconColorName = iconColorName
        // Stable-enough identity for ForEach (groups often share empty keys).
        if !key.isEmpty {
            self.id = key
        } else if !title.isEmpty {
            self.id = "title:\(title)"
        } else {
            self.id = "anon:\(value.hashValue)"
        }
    }
}

public enum SettingValue: Hashable, Sendable {
    case group(footer: String?, items: [SettingDescriptor])
    case toggle(subtitle: String? = nil)
    case select(values: [String], titles: [String])
    case multiselect(values: [String], titles: [String])
    case segment(options: [String])
    case text(placeholder: String = "", secure: Bool = false)
    case stepper(min: Double, max: Double, step: Double = 1)
    case page(page: SettingPageID, items: [SettingDescriptor] = [])
    case button(destructive: Bool = false)
    case custom(id: String)
    case info
}

/// In-memory / protocol-backed settings store used by SettingRow renderers.
@MainActor
public final class SettingStore: ObservableObject {
    private let service: any SettingsServing
    @Published public var revision: Int = 0

    public init(service: any SettingsServing) {
        self.service = service
    }

    public func bool(_ key: String) -> Bool {
        service.bool(forKey: key)
    }

    public func setBool(_ value: Bool, forKey key: String) {
        service.setBool(value, forKey: key)
        revision += 1
    }

    public func string(_ key: String) -> String {
        service.string(forKey: key) ?? ""
    }

    public func setString(_ value: String, forKey key: String) {
        service.setString(value, forKey: key)
        revision += 1
    }

    public func stringArray(_ key: String) -> [String] {
        service.stringArray(forKey: key)
    }

    public func setStringArray(_ value: [String], forKey key: String) {
        service.setStringArray(value, forKey: key)
        revision += 1
    }

    public func double(_ key: String) -> Double {
        service.double(forKey: key)
    }

    public func setDouble(_ value: Double, forKey key: String) {
        service.setDouble(value, forKey: key)
        revision += 1
    }

    public func isVisible(_ setting: SettingDescriptor) -> Bool {
        if let requires = setting.requires, !bool(requires) { return false }
        if let requiresFalse = setting.requiresFalse, bool(requiresFalse) { return false }
        return true
    }
}
