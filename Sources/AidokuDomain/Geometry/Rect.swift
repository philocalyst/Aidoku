//
//  Rect.swift
//  AidokuDomain
//
//  Pure rectangle type (Foundation-only; no CoreGraphics / UIKit).
//

/// Axis-aligned rectangle in unit or absolute coordinates.
public struct Rect: Hashable, Codable, Sendable {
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

    public var isEmpty: Bool { width <= 0 || height <= 0 }

    /// Whether the point lies inside this rect (inclusive of the min edge, exclusive of max).
    public func contains(x px: Double, y py: Double) -> Bool {
        px >= minX && px < maxX && py >= minY && py < maxY
    }

    public func contains(_ point: Point) -> Bool {
        contains(x: point.x, y: point.y)
    }

    public func intersection(_ other: Rect) -> Rect? {
        let nx = max(minX, other.minX)
        let ny = max(minY, other.minY)
        let mx = min(maxX, other.maxX)
        let my = min(maxY, other.maxY)
        let w = mx - nx
        let h = my - ny
        guard w > 0, h > 0 else { return nil }
        return Rect(x: nx, y: ny, width: w, height: h)
    }

    public static let zero = Rect(x: 0, y: 0, width: 0, height: 0)
    public static let unit = Rect(x: 0, y: 0, width: 1, height: 1)
}

/// 2D point (Foundation-only).
public struct Point: Hashable, Codable, Sendable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    public static let zero = Point(x: 0, y: 0)
}
