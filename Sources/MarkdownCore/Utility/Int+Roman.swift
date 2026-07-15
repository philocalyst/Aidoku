//
//  Int+Roman.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//  Used by list markers when rendering numbered lists with roman numerals.
//

import Foundation

extension Int {
    /// Returns a roman-numeral representation of this integer (1…3999), or `nil` if out of range.
    public var roman: String? {
        guard self > 0, self < 4000 else { return nil }

        let pairs: [(Int, String)] = [
            (1000, "m"), (900, "cm"), (500, "d"), (400, "cd"),
            (100, "c"), (90, "xc"), (50, "l"), (40, "xl"),
            (10, "x"), (9, "ix"), (5, "v"), (4, "iv"), (1, "i"),
        ]

        var remaining = self
        var result = ""
        for (value, numeral) in pairs {
            while remaining >= value {
                result += numeral
                remaining -= value
            }
        }
        return result
    }
}

extension ListMarkerValues.NumberStyle {
    /// Formats a 1-based list index according to this number style.
    public func format(_ index: Int) -> String {
        switch self {
        case .decimal:
            return "\(index)"
        case .lowerRoman:
            return index.roman ?? "\(index)"
        case .upperRoman:
            return index.roman?.uppercased() ?? "\(index)"
        case .lowerAlpha:
            return Self.alpha(index, uppercase: false)
        case .upperAlpha:
            return Self.alpha(index, uppercase: true)
        }
    }

    private static func alpha(_ index: Int, uppercase: Bool) -> String {
        guard index > 0 else { return "\(index)" }
        var n = index
        var result = ""
        let base = UnicodeScalar(uppercase ? 65 : 97)! // A or a
        while n > 0 {
            n -= 1
            let scalar = UnicodeScalar(base.value + UInt32(n % 26))!
            result = String(scalar) + result
            n /= 26
        }
        return result
    }
}
