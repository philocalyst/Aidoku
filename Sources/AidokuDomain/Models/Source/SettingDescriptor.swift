//
//  SettingDescriptor.swift
//  AidokuDomain
//
//  Pure settings tree (source settings + app settings), no UIKit types.
//

import Foundation

/// Setting control type string keys (wire-compatible with Shared `SettingItem.type`).
public enum SettingDescriptorType: String, Codable, Sendable, Hashable {
    case group
    case select
    case multiSelect = "multi-select"
    case toggle = "switch"
    case stepper
    case segment
    case text
    case page
    case button
    case link
    case login
    case editableList = "editable-list"
    case picker
    case custom
}

/// Recursive settings descriptor (Codable; field names match Shared `SettingItem`).
public struct SettingDescriptor: Hashable, Codable, Sendable, Identifiable {
    public var id: String { key ?? title ?? type.rawValue }

    public var type: SettingDescriptorType

    public var key: String?
    public var action: String?
    public var title: String?
    public var subtitle: String?
    public var footer: String?
    public var placeholder: String?
    public var values: [String]?
    public var titles: [String]?
    public var defaultValue: JsonAnyValue?
    public var notification: String?

    public var requires: String?
    public var requiresFalse: String?

    public var authToDisable: Bool?
    public var authToOpen: Bool?

    // stepper
    public var minimumValue: Double?
    public var maximumValue: Double?
    public var stepValue: Double?

    public var url: String?
    public var destructive: Bool?
    public var external: Bool?

    /// Nested items for group / page.
    public var items: [SettingDescriptor]?

    // text keyboard hints (raw UIKit enum ints kept for wire compat; ignored by SCUI)
    public var autocapitalizationType: Int?
    public var autocorrectionType: Int?
    public var spellCheckingType: Int?
    public var keyboardType: Int?
    public var returnKeyType: Int?

    // login
    public var logoutTitle: String?
    public var urlKey: String?
    public var method: String?

    public init(
        type: SettingDescriptorType,
        key: String? = nil,
        action: String? = nil,
        title: String? = nil,
        subtitle: String? = nil,
        footer: String? = nil,
        placeholder: String? = nil,
        values: [String]? = nil,
        titles: [String]? = nil,
        defaultValue: JsonAnyValue? = nil,
        notification: String? = nil,
        requires: String? = nil,
        requiresFalse: String? = nil,
        authToDisable: Bool? = nil,
        authToOpen: Bool? = nil,
        minimumValue: Double? = nil,
        maximumValue: Double? = nil,
        stepValue: Double? = nil,
        url: String? = nil,
        destructive: Bool? = nil,
        external: Bool? = nil,
        items: [SettingDescriptor]? = nil,
        autocapitalizationType: Int? = nil,
        autocorrectionType: Int? = nil,
        spellCheckingType: Int? = nil,
        keyboardType: Int? = nil,
        returnKeyType: Int? = nil,
        logoutTitle: String? = nil,
        urlKey: String? = nil,
        method: String? = nil
    ) {
        self.type = type
        self.key = key
        self.action = action
        self.title = title
        self.subtitle = subtitle
        self.footer = footer
        self.placeholder = placeholder
        self.values = values
        self.titles = titles
        self.defaultValue = defaultValue
        self.notification = notification
        self.requires = requires
        self.requiresFalse = requiresFalse
        self.authToDisable = authToDisable
        self.authToOpen = authToOpen
        self.minimumValue = minimumValue
        self.maximumValue = maximumValue
        self.stepValue = stepValue
        self.url = url
        self.destructive = destructive
        self.external = external
        self.items = items
        self.autocapitalizationType = autocapitalizationType
        self.autocorrectionType = autocorrectionType
        self.spellCheckingType = spellCheckingType
        self.keyboardType = keyboardType
        self.returnKeyType = returnKeyType
        self.logoutTitle = logoutTitle
        self.urlKey = urlKey
        self.method = method
    }

    enum CodingKeys: String, CodingKey {
        case type, key, action, title, subtitle, footer, placeholder
        case values, titles
        case defaultValue = "default"
        case notification, requires, requiresFalse
        case authToDisable, authToOpen
        case minimumValue, maximumValue, stepValue
        case url, destructive, external, items
        case autocapitalizationType, autocorrectionType, spellCheckingType
        case keyboardType, returnKeyType
        case logoutTitle, urlKey, method
    }

    // MARK: Factories

    public static func group(
        title: String? = nil,
        footer: String? = nil,
        items: [SettingDescriptor]
    ) -> SettingDescriptor {
        SettingDescriptor(type: .group, title: title, footer: footer, items: items)
    }

    public static func toggle(
        key: String,
        title: String,
        subtitle: String? = nil,
        defaultValue: Bool = false
    ) -> SettingDescriptor {
        SettingDescriptor(
            type: .toggle,
            key: key,
            title: title,
            subtitle: subtitle,
            defaultValue: .bool(defaultValue)
        )
    }

    public static func select(
        key: String,
        title: String,
        values: [String],
        titles: [String]? = nil,
        defaultValue: String? = nil
    ) -> SettingDescriptor {
        SettingDescriptor(
            type: .select,
            key: key,
            title: title,
            values: values,
            titles: titles,
            defaultValue: defaultValue.map { .string($0) }
        )
    }

    public static func stepper(
        key: String,
        title: String,
        minimum: Double,
        maximum: Double,
        step: Double = 1,
        defaultValue: Double = 0
    ) -> SettingDescriptor {
        SettingDescriptor(
            type: .stepper,
            key: key,
            title: title,
            defaultValue: .double(defaultValue),
            minimumValue: minimum,
            maximumValue: maximum,
            stepValue: step
        )
    }

    public static func link(
        title: String,
        url: String,
        external: Bool = true
    ) -> SettingDescriptor {
        SettingDescriptor(type: .link, title: title, url: url, external: external)
    }

    public static func page(
        title: String,
        items: [SettingDescriptor]
    ) -> SettingDescriptor {
        SettingDescriptor(type: .page, title: title, items: items)
    }

    /// Depth-first flatten of nested group/page items.
    public func flattened() -> [SettingDescriptor] {
        var result: [SettingDescriptor] = [self]
        if let items {
            for item in items {
                result.append(contentsOf: item.flattened())
            }
        }
        return result
    }

    /// All keyed leaves in the tree.
    public func keyedLeaves() -> [SettingDescriptor] {
        flattened().filter { $0.key != nil }
    }
}
