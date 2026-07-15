//
//  JsonHostImpl.swift
//  AidokuSources
//

import AidokuDomain
import Foundation

public actor FoundationJsonHost: JsonHost {
    private var nextId: Int32 = 0
    private var values: [Int32: JSONValue] = [:]

    public init() {}

    public func parse(_ data: Data) async throws -> Int32 {
        let value: JSONValue
        do {
            value = try JSONDecoder().decode(JSONValue.self, from: data)
        } catch {
            throw AidokuError.invalidData("Invalid JSON: \(error.localizedDescription)")
        }
        switch value {
        case .object, .array:
            break
        default:
            throw AidokuError.invalidData("JSON root must be object or array")
        }
        nextId += 1
        values[nextId] = value
        return nextId
    }

    public func release(_ handle: Int32) async {
        values[handle] = nil
    }

    public func readValue(_ handle: Int32) async -> JSONValue? {
        values[handle]
    }
}
