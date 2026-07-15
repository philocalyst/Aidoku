//
//  RelativeSize.swift
//  MarkdownCore
//
//  Ported (values only) from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// Represents a relative size or length, such as a width, padding, or font size.
///
/// Use ``em(_:)`` for sizes relative to the current (scaled) font size, and
/// ``rem(_:)`` for sizes relative to the root font size.
public struct RelativeSize: Hashable, Sendable, Codable {
    public enum Unit: Hashable, Sendable, Codable {
        case em
        case rem
    }

    public var value: Double
    public var unit: Unit

    public init(value: Double, unit: Unit) {
        self.value = value
        self.unit = unit
    }

    /// A size with a value of zero.
    public static let zero = RelativeSize(value: 0, unit: .rem)

    /// Creates a size value relative to the current (scaled) font size.
    public static func em(_ value: Double) -> RelativeSize {
        .init(value: value, unit: .em)
    }

    /// Creates a size value relative to the root font size.
    public static func rem(_ value: Double) -> RelativeSize {
        .init(value: value, unit: .rem)
    }

    /// Resolves this relative size to absolute points.
    public func points(relativeTo fontProperties: FontProperties = .init()) -> Double {
        switch unit {
        case .em:
            return (value * fontProperties.scaledSize).rounded()
        case .rem:
            return (value * fontProperties.size).rounded()
        }
    }
}
