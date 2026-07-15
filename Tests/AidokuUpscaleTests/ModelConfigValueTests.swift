//
//  ModelConfigValueTests.swift
//  AidokuUpscaleTests
//

import AidokuUpscale
import XCTest

final class ModelConfigValueTests: XCTestCase {
    func testJSONRoundTrip() throws {
        let info = ModelInfo(
            name: "cfg",
            type: "multiarray",
            config: [
                "inputName": .string("input"),
                "scale": .int(2),
                "enabled": .bool(true),
                "shape": .intArray([1, 3, 64, 64]),
            ],
            file: "x.mlmodel"
        )
        let data = try JSONEncoder().encode(info)
        let decoded = try JSONDecoder().decode(ModelInfo.self, from: data)
        XCTAssertEqual(decoded, info)
        XCTAssertEqual(decoded.rawConfig["scale"] as? Int, 2)
        XCTAssertEqual(decoded.rawConfig["inputName"] as? String, "input")
    }
}
