//
//  JSONCoding.swift
//  AidokuPersistence
//

import Foundation
import GRDB

enum JSONCoding {
    static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.sortedKeys]
        return e
    }()

    static let decoder = JSONDecoder()

    static func encodeStringArray(_ values: [String]?) -> String? {
        guard let values, !values.isEmpty else { return nil }
        return (try? encoder.encode(values)).flatMap { String(data: $0, encoding: .utf8) }
    }

    static func decodeStringArray(_ raw: String?) -> [String] {
        guard let raw, let data = raw.data(using: .utf8) else { return [] }
        return (try? decoder.decode([String].self, from: data)) ?? []
    }
}

// MARK: - Optional date helpers for GRDB

extension Date {
    /// Core Data default epoch used in several model attributes (`-978285600`).
    static let coreDataReferenceEpoch = Date(timeIntervalSinceReferenceDate: 0)
}
