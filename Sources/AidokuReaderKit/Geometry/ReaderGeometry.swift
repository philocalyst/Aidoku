//
//  ReaderGeometry.swift
//  AidokuReaderKit
//
//  Platform-agnostic geometry used by pure reader logic (tap zones, layout math).
//

/// Normalized or absolute 2D point.
public struct ReaderPoint: Sendable, Hashable, Codable, Equatable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    /// Normalize absolute coordinates into 0…1 space for a given viewport size.
    public func normalized(in size: ReaderSize) -> ReaderPoint {
        ReaderPoint(
            x: size.width > 0 ? x / size.width : 0,
            y: size.height > 0 ? y / size.height : 0
        )
    }
}

/// Width/height pair.
public struct ReaderSize: Sendable, Hashable, Codable, Equatable {
    public var width: Double
    public var height: Double

    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }

    public static let zero = ReaderSize(width: 0, height: 0)

    public var isLandscape: Bool { width > height }
    public var isPortrait: Bool { height >= width }
    public var aspectRatio: Double {
        height > 0 ? width / height : 0
    }
}

/// Axis-aligned rectangle (origin top-left, y grows downward — same as UIKit).
public struct ReaderRect: Sendable, Hashable, Codable, Equatable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public var minX: Double { x }
    public var minY: Double { y }
    public var maxX: Double { x + width }
    public var maxY: Double { y + height }
    public var midX: Double { x + width / 2 }
    public var midY: Double { y + height / 2 }
    public var size: ReaderSize { ReaderSize(width: width, height: height) }
    public var origin: ReaderPoint { ReaderPoint(x: x, y: y) }

    public func contains(_ point: ReaderPoint) -> Bool {
        point.x >= minX && point.x <= maxX && point.y >= minY && point.y <= maxY
    }

    /// Normalize absolute bounds into 0…1 relative space.
    public func normalized(in size: ReaderSize) -> ReaderRect {
        ReaderRect(
            x: size.width > 0 ? x / size.width : 0,
            y: size.height > 0 ? y / size.height : 0,
            width: size.width > 0 ? width / size.width : 0,
            height: size.height > 0 ? height / size.height : 0
        )
    }

    public static let zero = ReaderRect(x: 0, y: 0, width: 0, height: 0)
    public static let unit = ReaderRect(x: 0, y: 0, width: 1, height: 1)
}
