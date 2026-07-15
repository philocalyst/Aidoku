//
//  ReadingMode+ReaderKit.swift
//  AidokuReaderKit
//
//  Re-exports Domain reading mode helpers used by the reader pipeline.
//

import AidokuDomain

// `ReadingMode` lives in AidokuDomain — ReaderKit consumers import AidokuReaderKit
// and use Domain's mode enum via this module's public dependency surface.

public typealias DomainReadingMode = AidokuDomain.ReadingMode

public extension ReadingMode {
    /// Map string settings values (including legacy "scroll") onto modes.
    static func fromSettings(_ raw: String?) -> ReadingMode? {
        guard let raw else { return nil }
        switch raw {
        case "rtl": return .rtl
        case "ltr": return .ltr
        case "vertical": return .vertical
        case "webtoon", "scroll": return .webtoon
        case "continuous": return .continuous
        default: return ReadingMode(rawValue: raw)
        }
    }

    /// Classic Aidoku integer raw values (legacy Core Data source mode).
    init?(legacyInt: Int) {
        switch legacyInt {
        case 0: self = .unknown
        case 1: self = .rtl
        case 2: self = .ltr
        case 3: self = .vertical
        case 4: self = .webtoon
        case 5: self = .continuous
        default: return nil
        }
    }

    var legacyInt: Int {
        switch self {
        case .unknown: 0
        case .rtl: 1
        case .ltr: 2
        case .vertical: 3
        case .webtoon: 4
        case .continuous: 5
        }
    }
}
