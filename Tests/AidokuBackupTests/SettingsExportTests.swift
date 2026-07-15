//
//  SettingsExportTests.swift
//  AidokuBackupTests
//

import AidokuBackup
import XCTest

final class SettingsExportTests: XCTestCase {
    func testAllowedPrefixesPass() {
        let raw: [String: Any] = [
            "General.incognito": true,
            "Library.opensReaderView": false,
            "Reader.cropBorders": true,
            "Downloads.compress": true,
            "Browse.showNSFW": false,
        ]
        let exported = SettingsExport.exportSettings(from: raw, includeSensitive: true)
        XCTAssertEqual(exported.count, 5)
    }

    func testExcludedKeysDropped() {
        let raw: [String: Any] = [
            "Browse.sourceLists": ["https://x"],
            "General.icloudSync": true,
            "General.incognito": false,
        ]
        let exported = SettingsExport.exportSettings(from: raw, includeSensitive: true)
        XCTAssertNil(exported["Browse.sourceLists"])
        XCTAssertNil(exported["General.icloudSync"])
        XCTAssertEqual(exported["General.incognito"]?.boolValue, false)
    }

    func testSensitiveKeysStrippedUnlessRequested() {
        let raw: [String: Any] = [
            "Tracker.anilist.token": "secret",
            "General.incognito": true,
            "Token.refresh": "xyz",
        ]
        let redacted = SettingsExport.exportSettings(from: raw, includeSensitive: false)
        XCTAssertNil(redacted["Tracker.anilist.token"])
        XCTAssertNil(redacted["Token.refresh"])
        XCTAssertEqual(redacted["General.incognito"]?.boolValue, true)

        let full = SettingsExport.exportSettings(from: raw, includeSensitive: true)
        XCTAssertEqual(full["Tracker.anilist.token"]?.stringValue, "secret")
    }

    func testSourceKeyedSettingsIncluded() {
        let raw: [String: Any] = [
            "my.source.setting": "value",
            "unrelated.key": 1,
        ]
        let exported = SettingsExport.exportSettings(
            from: raw,
            includeSensitive: true,
            sourceKeys: ["my.source"]
        )
        XCTAssertEqual(exported["my.source.setting"]?.stringValue, "value")
        XCTAssertNil(exported["unrelated.key"])
    }

    func testRestoreFiltersExcludedPrefixes() {
        let settings: [String: JsonAnyValue] = [
            "General.incognito": .bool(true),
            "Data.downloadQueueState": .string("nope"),
            "Flag.something": .bool(true),
            "Browse.sourceLists": .array(["x"]),
        ]
        let filtered = SettingsExport.filterSettingsForRestore(settings)
        XCTAssertEqual(filtered["General.incognito"]?.boolValue, true)
        XCTAssertNil(filtered["Data.downloadQueueState"])
        XCTAssertNil(filtered["Flag.something"])
        XCTAssertNil(filtered["Browse.sourceLists"])
    }

    func testApplySettingsWritesRawValues() {
        let settings: [String: JsonAnyValue] = [
            "General.incognito": .bool(true),
            "Library.sort": .int(2),
            "Reader.padding": .double(1.5),
            "Search.recent": .array(["a", "b"]),
        ]
        var target: [String: Any] = [:]
        SettingsExport.applySettings(settings, to: &target)
        XCTAssertEqual(target["General.incognito"] as? Bool, true)
        XCTAssertEqual(target["Library.sort"] as? Int, 2)
        XCTAssertEqual(target["Reader.padding"] as? Double, 1.5)
        XCTAssertEqual(target["Search.recent"] as? [String], ["a", "b"])
    }

    func testJsonAnyValueRoundTrip() throws {
        let values: [String: JsonAnyValue] = [
            "s": .string("hi"),
            "i": .int(3),
            "b": .bool(true),
            "d": .double(1.25),
            "a": .array(["x"]),
            "ia": .intArray([1, 2]),
        ]
        let data = try JSONEncoder().encode(values)
        let decoded = try JSONDecoder().decode([String: JsonAnyValue].self, from: data)
        XCTAssertEqual(decoded["s"]?.stringValue, "hi")
        XCTAssertEqual(decoded["i"]?.intValue, 3)
        XCTAssertEqual(decoded["b"]?.boolValue, true)
        XCTAssertEqual(decoded["d"]?.doubleValue, 1.25)
        XCTAssertEqual(decoded["a"]?.stringArrayValue, ["x"])
        XCTAssertEqual(decoded["ia"]?.intArrayValue, [1, 2])
    }
}
