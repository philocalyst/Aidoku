//
//  JsonAnyValueAndSettingsTests.swift
//  AidokuDomainTests
//

import AidokuDomain
import XCTest

final class JsonAnyValueAndSettingsTests: XCTestCase {
    func testJsonAnyValueRoundTrip() throws {
        let values: [String: JsonAnyValue] = [
            "b": .bool(true),
            "i": .int(42),
            "d": .double(3.5),
            "s": .string("hi"),
            "a": .array(["x", "y"]),
            "ia": .intArray([1, 2]),
            "o": .object(["nested": .string("v")]),
            "n": .null(),
        ]
        let data = try JSONEncoder().encode(values)
        let decoded = try JSONDecoder().decode([String: JsonAnyValue].self, from: data)
        XCTAssertEqual(decoded["b"]?.boolValue, true)
        XCTAssertEqual(decoded["i"]?.intValue, 42)
        XCTAssertEqual(decoded["d"]?.doubleValue, 3.5)
        XCTAssertEqual(decoded["s"]?.stringValue, "hi")
        XCTAssertEqual(decoded["a"]?.stringArrayValue, ["x", "y"])
        XCTAssertEqual(decoded["ia"]?.intArrayValue, [1, 2])
        XCTAssertEqual(decoded["o"]?.objectValue?["nested"]?.stringValue, "v")
        XCTAssertEqual(decoded["n"]?.type, .null)
    }

    func testSettingDescriptorTree() throws {
        let tree = SettingDescriptor.group(
            title: "Reader",
            items: [
                .toggle(key: "Reader.crop", title: "Crop Borders", defaultValue: true),
                .select(
                    key: "Reader.tapZones",
                    title: "Tap Zones",
                    values: DefaultTapZones.allCases.map(\.rawValue),
                    defaultValue: DefaultTapZones.leftRight.rawValue
                ),
                .stepper(key: "Reader.scale", title: "Scale", minimum: 0.5, maximum: 3, step: 0.1, defaultValue: 1),
                .page(title: "Advanced", items: [
                    .link(title: "Docs", url: "https://aidoku.app"),
                ]),
            ]
        )

        XCTAssertEqual(tree.type, .group)
        XCTAssertEqual(tree.items?.count, 4)
        let leaves = tree.keyedLeaves()
        XCTAssertEqual(Set(leaves.compactMap(\.key)), ["Reader.crop", "Reader.tapZones", "Reader.scale"])

        let data = try JSONEncoder().encode(tree)
        let decoded = try JSONDecoder().decode(SettingDescriptor.self, from: data)
        XCTAssertEqual(decoded.title, "Reader")
        // Coding key "default" for defaultValue
        XCTAssertEqual(decoded.items?.first?.defaultValue?.boolValue, true)
    }

    func testFilterValueCodable() throws {
        let values: [FilterValue] = [
            .text(id: "title", value: "one piece"),
            .sort(SortFilterValue(id: "sort", index: 2, ascending: true)),
            .check(id: "genre", value: 1),
            .select(id: "status", value: "ongoing"),
            .multiselect(id: "tags", included: ["a"], excluded: ["b"]),
            .range(id: "year", from: 2000, to: 2020),
        ]
        let data = try JSONEncoder().encode(values)
        let decoded = try JSONDecoder().decode([FilterValue].self, from: data)
        XCTAssertEqual(decoded, values)
        XCTAssertEqual(decoded.map(\.id), ["title", "sort", "genre", "status", "tags", "year"])
    }

    func testSavedSearch() throws {
        let search = SavedSearch(
            name: "Action",
            search: "shonen",
            filters: [.select(id: "genre", value: "action")]
        )
        let data = try JSONEncoder().encode(search)
        let decoded = try JSONDecoder().decode(SavedSearch.self, from: data)
        XCTAssertEqual(decoded.name, "Action")
        XCTAssertEqual(decoded.filters.first?.id, "genre")
    }
}
