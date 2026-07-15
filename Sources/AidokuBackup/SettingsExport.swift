//
//  SettingsExport.swift
//  AidokuBackup
//
//  Port of BackupManager settings filter logic (no UIKit / UserDefaults coupling required).
//

import Foundation

/// Filters and converts settings dictionaries for backup export / restore.
public enum SettingsExport {
    public static let excludedSettings: Set<String> = [
        "Browse.sourceLists", // stored separately
        "General.icloudSync",
    ]

    public static let excludedSettingsPrefixes: [String] = [
        "Flag",
        "Data",
    ]

    public static let allowedSettingsPrefixes: [String] = [
        "General",
        "Library",
        "Browse",
        "History",
        "Reader",
        "Tracker",
        "Tracking",
        "AutomaticBackups",
        "Downloads",
        "Manga",
        "Logs",
        "Search",
        "Token",
    ]

    private static let sensitiveKeywords = ["login", "password", "token", "auth", "cookie"]

    /// Filter already-converted settings for backup export (Sendable path used by `BackupContentProvider`).
    public static func exportSettings(
        from settings: [String: JsonAnyValue],
        includeSensitive: Bool,
        sourceKeys: [String] = []
    ) -> [String: JsonAnyValue] {
        var result: [String: JsonAnyValue] = [:]

        for (key, value) in settings {
            if !includeSensitive,
               sensitiveKeywords.contains(where: { key.lowercased().contains($0) }) {
                continue
            }
            guard
                allowedSettingsPrefixes.contains(where: { key.hasPrefix($0) })
                    || sourceKeys.contains(where: { key.hasPrefix($0) }),
                !excludedSettings.contains(key),
                value.type != .null
            else {
                continue
            }
            result[key] = value
        }

        return result
    }

    /// Convert a raw settings dictionary (e.g. UserDefaults representation) into backup-safe values.
    /// Prefer converting to `[String: JsonAnyValue]` in the host, then calling the Sendable overload.
    public static func exportSettings(
        from raw: [String: Any],
        includeSensitive: Bool,
        sourceKeys: [String] = []
    ) -> [String: JsonAnyValue] {
        var allSettings = raw

        if !includeSensitive {
            for key in allSettings.keys where sensitiveKeywords.contains(where: { key.lowercased().contains($0) }) {
                allSettings.removeValue(forKey: key)
            }
        }

        var converted: [String: JsonAnyValue] = [:]

        for (key, value) in allSettings {
            guard
                allowedSettingsPrefixes.contains(where: { key.hasPrefix($0) })
                    || sourceKeys.contains(where: { key.hasPrefix($0) }),
                !excludedSettings.contains(key)
            else {
                continue
            }

            // Wire-compatible conversion set matches legacy BackupManager.exportSettings.
            if let value = value as? String {
                converted[key] = .string(value)
            } else if let value = value as? Int {
                converted[key] = .int(value)
            } else if let value = value as? Double {
                converted[key] = .double(value)
            } else if let value = value as? Bool {
                converted[key] = .bool(value)
            } else if let value = value as? [String] {
                converted[key] = .array(value)
            }
        }

        return converted
    }

    /// Convert a heterogeneous settings dictionary into Sendable `JsonAnyValue` entries.
    public static func convertRawSettings(_ raw: [String: Any]) -> [String: JsonAnyValue] {
        var result: [String: JsonAnyValue] = [:]
        for (key, value) in raw {
            if let converted = JsonAnyValue.from(value) {
                result[key] = converted
            }
        }
        return result
    }

    /// Filter settings during restore: drop disallowed / excluded keys.
    public static func filterSettingsForRestore(
        _ settings: [String: JsonAnyValue],
        sourceKeyPrefixes: [String] = []
    ) -> [String: JsonAnyValue] {
        var result: [String: JsonAnyValue] = [:]
        for (key, value) in settings {
            let hasAllowedPrefix = allowedSettingsPrefixes.contains(where: { key.hasPrefix($0) })
                || sourceKeyPrefixes.contains(where: { key.hasPrefix($0) })
            guard
                hasAllowedPrefix,
                !excludedSettings.contains(key),
                !excludedSettingsPrefixes.contains(where: { key.hasPrefix($0) })
            else {
                continue
            }
            result[key] = value
        }
        return result
    }

    /// Apply filtered settings into a Sendable `JsonAnyValue` dictionary.
    public static func applySettings(
        _ settings: [String: JsonAnyValue],
        to target: inout [String: JsonAnyValue],
        sourceKeyPrefixes: [String] = []
    ) {
        let filtered = filterSettingsForRestore(settings, sourceKeyPrefixes: sourceKeyPrefixes)
        for (key, value) in filtered {
            target[key] = value
        }
    }

    /// Apply filtered settings into a mutable raw dictionary (stand-in for UserDefaults).
    public static func applySettings(
        _ settings: [String: JsonAnyValue],
        to target: inout [String: Any],
        sourceKeyPrefixes: [String] = []
    ) {
        let filtered = filterSettingsForRestore(settings, sourceKeyPrefixes: sourceKeyPrefixes)
        for (key, value) in filtered {
            if let raw = value.toRaw() {
                target[key] = raw
            }
        }
    }
}
