//
//  TapZone.swift
//  AidokuDomain
//
//  Pure tap-zone navigation regions (no CoreGraphics).
//  Reference: https://github.com/mihonapp/mihon (reader navigation)
//

/// Reader edge-tap navigation layout.
public struct TapZone: Hashable, Codable, Sendable {
    public enum RegionType: String, Codable, Sendable, Hashable {
        case left
        case right
    }

    public struct Region: Hashable, Codable, Sendable {
        /// Bounds in relative coordinates (0…1 of the reader viewport).
        public var bounds: Rect
        public var type: RegionType

        public init(bounds: Rect, type: RegionType) {
            self.bounds = bounds
            self.type = type
        }
    }

    public var regions: [Region]

    public init(regions: [Region]) {
        self.regions = regions
    }

    /// Resolve the region type for a relative point, if any.
    public func regionType(at point: Point) -> RegionType? {
        for region in regions where region.bounds.contains(point) {
            return region.type
        }
        return nil
    }

    public func regionType(x: Double, y: Double) -> RegionType? {
        regionType(at: Point(x: x, y: y))
    }

    // MARK: Presets

    public static let leftRight = TapZone(
        regions: [
            Region(bounds: Rect(x: 0, y: 0, width: 1.0 / 3.0, height: 1), type: .left),
            Region(bounds: Rect(x: 2.0 / 3.0, y: 0, width: 1.0 / 3.0, height: 1), type: .right),
        ]
    )

    public static let lShaped = TapZone(
        regions: [
            Region(bounds: Rect(x: 0, y: 1.0 / 3.0, width: 1.0 / 3.0, height: 1.0 / 3.0), type: .left),
            Region(bounds: Rect(x: 0, y: 0, width: 1, height: 1.0 / 3.0), type: .left),
            Region(bounds: Rect(x: 2.0 / 3.0, y: 1.0 / 3.0, width: 1.0 / 3.0, height: 2.0 / 3.0), type: .right),
            Region(bounds: Rect(x: 0, y: 2.0 / 3.0, width: 2.0 / 3.0, height: 1.0 / 3.0), type: .right),
        ]
    )

    public static let kindle = TapZone(
        regions: [
            Region(bounds: Rect(x: 0, y: 1.0 / 3.0, width: 1.0 / 3.0, height: 2.0 / 3.0), type: .left),
            Region(bounds: Rect(x: 1.0 / 3.0, y: 1.0 / 3.0, width: 2.0 / 3.0, height: 2.0 / 3.0), type: .right),
        ]
    )

    public static let edge = TapZone(
        regions: [
            Region(bounds: Rect(x: 0, y: 0, width: 1.0 / 3.0, height: 1), type: .right),
            Region(bounds: Rect(x: 1.0 / 3.0, y: 2.0 / 3.0, width: 1.0 / 3.0, height: 1.0 / 3.0), type: .left),
            Region(bounds: Rect(x: 2.0 / 3.0, y: 0, width: 1.0 / 3.0, height: 1), type: .right),
        ]
    )
}

/// Built-in tap-zone presets selectable in settings.
public enum DefaultTapZones: String, Codable, Sendable, CaseIterable, Hashable {
    case automatic = "auto"
    case leftRight = "left-right"
    case lShaped = "l-shaped"
    case kindle = "kindle"
    case edge = "edge"
    case disabled = "disabled"

    public var value: String { rawValue }

    public var tapZone: TapZone? {
        switch self {
        case .automatic: nil
        case .leftRight: .leftRight
        case .lShaped: .lShaped
        case .kindle: .kindle
        case .edge: .edge
        case .disabled: nil
        }
    }
}
