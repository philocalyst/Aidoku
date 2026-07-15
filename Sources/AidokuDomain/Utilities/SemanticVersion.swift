//
//  SemanticVersion.swift
//  AidokuDomain
//

import Foundation

/// Lightweight semantic version comparison (pure logic).
public struct SemanticVersion: Sendable, Comparable, Hashable, CustomStringConvertible {
    public let components: [String]

    public init(_ string: String) {
        components = string.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
    }

    public var description: String {
        components.joined(separator: ".")
    }

    /// Numeric components padded for equality/hash stability (`2.0` == `2.0.0`).
    private var normalizedNumeric: [Int] {
        var nums = components.map { Int($0) ?? 0 }
        while nums.last == 0, nums.count > 1 {
            nums.removeLast()
        }
        return nums
    }

    private func compare(to other: SemanticVersion) -> ComparisonResult {
        var lhs = components
        var rhs = other.components
        while lhs.count < rhs.count { lhs.append("0") }
        while rhs.count < lhs.count { rhs.append("0") }

        for (a, b) in zip(lhs, rhs) {
            if let ai = Int(a), let bi = Int(b) {
                if ai < bi { return .orderedAscending }
                if ai > bi { return .orderedDescending }
            } else {
                let result = a.compare(b, options: .numeric)
                if result != .orderedSame { return result }
            }
        }
        return .orderedSame
    }

    public static func == (lhs: SemanticVersion, rhs: SemanticVersion) -> Bool {
        lhs.compare(to: rhs) == .orderedSame
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(normalizedNumeric)
    }

    public static func < (lhs: SemanticVersion, rhs: SemanticVersion) -> Bool {
        lhs.compare(to: rhs) == .orderedAscending
    }
}
