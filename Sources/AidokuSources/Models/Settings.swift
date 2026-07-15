//
//  Settings.swift
//  AidokuSources
//
//  Platform-agnostic setting descriptors (no UIKit keyboard / return-key enums).
//

import Foundation

public enum SettingValue: Hashable, Codable, Sendable {
    case group(GroupSetting)
    case text(TextSetting)
    case toggle(ToggleSetting)
    case select(SelectSetting)
    case multiselect(options: [String], ids: [String]?, defaultValue: [String]?)
    case stepper(StepperSetting)
    case login(LoginSetting)
    case editableList(EditableListSetting)
    case button(title: String, destructive: Bool)
    case link(url: String, external: Bool)
}

public struct GroupSetting: Hashable, Codable, Sendable {
    public var footer: String?
    public var items: [Setting]

    public init(footer: String? = nil, items: [Setting]) {
        self.footer = footer
        self.items = items
    }
}

public struct TextSetting: Hashable, Codable, Sendable {
    public var placeholder: String?
    public var defaultValue: String?
    public var autocorrectionDisabled: Bool
    public var isURL: Bool
    public var isSecure: Bool

    public init(
        placeholder: String? = nil,
        defaultValue: String? = nil,
        autocorrectionDisabled: Bool = false,
        isURL: Bool = false,
        isSecure: Bool = false
    ) {
        self.placeholder = placeholder
        self.defaultValue = defaultValue
        self.autocorrectionDisabled = autocorrectionDisabled
        self.isURL = isURL
        self.isSecure = isSecure
    }
}

public struct ToggleSetting: Hashable, Codable, Sendable {
    public var subtitle: String?
    public var defaultValue: Bool

    public init(subtitle: String? = nil, defaultValue: Bool = false) {
        self.subtitle = subtitle
        self.defaultValue = defaultValue
    }
}

public struct SelectSetting: Hashable, Codable, Sendable {
    public var options: [String]
    public var ids: [String]?
    public var defaultValue: String?

    public init(options: [String], ids: [String]? = nil, defaultValue: String? = nil) {
        self.options = options
        self.ids = ids
        self.defaultValue = defaultValue
    }
}

public struct StepperSetting: Hashable, Codable, Sendable {
    public var minimumValue: Double
    public var maximumValue: Double
    public var stepValue: Double
    public var defaultValue: Double

    public init(minimumValue: Double, maximumValue: Double, stepValue: Double, defaultValue: Double) {
        self.minimumValue = minimumValue
        self.maximumValue = maximumValue
        self.stepValue = stepValue
        self.defaultValue = defaultValue
    }
}

public enum LoginMethod: String, Codable, Sendable {
    case basic
    case oauth
    case web
}

public struct LoginSetting: Hashable, Codable, Sendable {
    public var method: LoginMethod
    public var useEmail: Bool
    public var logoutTitle: String?

    public init(method: LoginMethod = .basic, useEmail: Bool = false, logoutTitle: String? = nil) {
        self.method = method
        self.useEmail = useEmail
        self.logoutTitle = logoutTitle
    }
}

public struct EditableListSetting: Hashable, Codable, Sendable {
    public var lineLimit: Int
    public var inline: Bool
    public var placeholder: String?

    public init(lineLimit: Int = 1, inline: Bool = true, placeholder: String? = nil) {
        self.lineLimit = lineLimit
        self.inline = inline
        self.placeholder = placeholder
    }
}

public struct Setting: Hashable, Codable, Sendable, Identifiable {
    public var key: String?
    public var title: String?
    public var notification: String?
    public var requires: String?
    public var requiresFalse: String?
    public var refreshes: [String]
    public var value: SettingValue

    public var id: String { key ?? title ?? UUID().uuidString }

    public init(
        key: String? = nil,
        title: String? = nil,
        notification: String? = nil,
        requires: String? = nil,
        requiresFalse: String? = nil,
        refreshes: [String] = [],
        value: SettingValue
    ) {
        self.key = key
        self.title = title
        self.notification = notification
        self.requires = requires
        self.requiresFalse = requiresFalse
        self.refreshes = refreshes
        self.value = value
    }
}
