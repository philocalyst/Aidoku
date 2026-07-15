//
//  TapZone.swift
//  AidokuReaderKit
//
//  Pure tap-zone geometry + hit testing (ported from Shared/Models/TapZone.swift).
//  Reference: https://github.com/mihonapp/mihon/.../viewer/navigation
//

import AidokuDomain

/// Region role inside a tap-zone layout.
public enum TapZoneRegionType: String, Sendable, Hashable, Codable, CaseIterable {
    case left
    case right
}

/// One rectangular hit region in normalized (0…1) coordinates.
public struct TapZoneRegion: Sendable, Hashable, Codable, Equatable {
    public var bounds: ReaderRect
    public var type: TapZoneRegionType

    public init(bounds: ReaderRect, type: TapZoneRegionType) {
        self.bounds = bounds
        self.type = type
    }
}

/// A named collection of regions used for page-turn taps.
public struct TapZone: Sendable, Hashable, Codable, Equatable {
    public var regions: [TapZoneRegion]

    public init(regions: [TapZoneRegion]) {
        self.regions = regions
    }

    // MARK: - Presets

    public static let leftRight = TapZone(
        regions: [
            TapZoneRegion(bounds: ReaderRect(x: 0, y: 0, width: 1.0 / 3.0, height: 1), type: .left),
            TapZoneRegion(bounds: ReaderRect(x: 2.0 / 3.0, y: 0, width: 1.0 / 3.0, height: 1), type: .right),
        ]
    )

    public static let lShaped = TapZone(
        regions: [
            TapZoneRegion(bounds: ReaderRect(x: 0, y: 1.0 / 3.0, width: 1.0 / 3.0, height: 1.0 / 3.0), type: .left),
            TapZoneRegion(bounds: ReaderRect(x: 0, y: 0, width: 1, height: 1.0 / 3.0), type: .left),
            TapZoneRegion(bounds: ReaderRect(x: 2.0 / 3.0, y: 1.0 / 3.0, width: 1.0 / 3.0, height: 2.0 / 3.0), type: .right),
            TapZoneRegion(bounds: ReaderRect(x: 0, y: 2.0 / 3.0, width: 2.0 / 3.0, height: 1.0 / 3.0), type: .right),
        ]
    )

    public static let kindle = TapZone(
        regions: [
            TapZoneRegion(bounds: ReaderRect(x: 0, y: 1.0 / 3.0, width: 1.0 / 3.0, height: 2.0 / 3.0), type: .left),
            TapZoneRegion(bounds: ReaderRect(x: 1.0 / 3.0, y: 1.0 / 3.0, width: 2.0 / 3.0, height: 2.0 / 3.0), type: .right),
        ]
    )

    public static let edge = TapZone(
        regions: [
            TapZoneRegion(bounds: ReaderRect(x: 0, y: 0, width: 1.0 / 3.0, height: 1), type: .right),
            TapZoneRegion(bounds: ReaderRect(x: 1.0 / 3.0, y: 2.0 / 3.0, width: 1.0 / 3.0, height: 1.0 / 3.0), type: .left),
            TapZoneRegion(bounds: ReaderRect(x: 2.0 / 3.0, y: 0, width: 1.0 / 3.0, height: 1), type: .right),
        ]
    )
}

/// User-selectable tap-zone preset identifiers (stored as raw string values).
public enum DefaultTapZones: String, Sendable, Hashable, Codable, CaseIterable {
    case automatic = "auto"
    case leftRight = "left-right"
    case lShaped = "l-shaped"
    case kindle = "kindle"
    case edge = "edge"
    case disabled = "disabled"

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

    public var titleKey: String {
        switch self {
        case .automatic: "AUTOMATIC"
        case .leftRight: "ZONE_LEFT_RIGHT"
        case .lShaped: "ZONE_L_SHAPED"
        case .kindle: "ZONE_KINDLE"
        case .edge: "ZONE_EDGE"
        case .disabled: "DISABLED"
        }
    }
}

/// Outcome of a single tap against the reader surface.
public enum TapZoneAction: Sendable, Hashable, Codable {
    /// Move toward the previous page/chapter (respects reading direction at the call site).
    case moveLeft
    /// Move toward the next page/chapter.
    case moveRight
    /// No zone hit — typically toggles chrome visibility.
    case toggleChrome
}

/// Pure hit-testing helpers for tap zones.
public enum TapZoneHitTesting: Sendable {
    /// Resolve a normalized (0…1) point against a zone layout.
    ///
    /// - Parameters:
    ///   - point: Normalized coordinates relative to the reader viewport.
    ///   - zone: Active zone layout, or `nil` when tap zones are disabled / auto-unresolved.
    ///   - invert: When true, left and right actions are swapped (matches `Reader.invertTapZones`).
    /// - Returns: Navigation or chrome action.
    public static func action(
        at point: ReaderPoint,
        zone: TapZone?,
        invert: Bool = false
    ) -> TapZoneAction {
        guard let zone else {
            return .toggleChrome
        }

        let regionType = zone.regions
            .first { $0.bounds.contains(point) }
            .map(\.type)

        guard let regionType else {
            return .toggleChrome
        }

        switch (regionType, invert) {
        case (.left, false), (.right, true):
            return .moveLeft
        case (.right, false), (.left, true):
            return .moveRight
        }
    }

    /// Convenience for absolute coordinates in a known viewport size.
    public static func action(
        absolutePoint: ReaderPoint,
        viewport: ReaderSize,
        zone: TapZone?,
        invert: Bool = false
    ) -> TapZoneAction {
        action(at: absolutePoint.normalized(in: viewport), zone: zone, invert: invert)
    }

    /// Resolve the automatic preset based on reader kind (paged vs scroll/text).
    public static func resolveAutomatic(for readerKind: ReaderKind) -> TapZone {
        switch readerKind {
        case .paged, .textPaged:
            return .leftRight
        case .webtoon, .textScroll:
            return .lShaped
        }
    }

    /// Pick the effective zone for a configuration + reader kind.
    public static func effectiveZone(
        preset: DefaultTapZones,
        readerKind: ReaderKind
    ) -> TapZone? {
        switch preset {
        case .automatic:
            return resolveAutomatic(for: readerKind)
        case .disabled:
            return nil
        case .leftRight, .lShaped, .kindle, .edge:
            return preset.tapZone
        }
    }

    /// Region type under a point without applying invert (for debug overlays).
    public static func regionType(
        at point: ReaderPoint,
        zone: TapZone?
    ) -> TapZoneRegionType? {
        zone?.regions.first { $0.bounds.contains(point) }?.type
    }
}

/// High-level reader surface classification (drives automatic tap zones & layout).
public enum ReaderKind: String, Sendable, Hashable, Codable, CaseIterable {
    case paged
    case webtoon
    case textPaged
    case textScroll

    public init(readingMode: ReadingMode, textStyle: TextReaderStyle = .scroll) {
        switch readingMode {
        case .rtl, .ltr, .vertical:
            self = .paged
        case .unknown, .webtoon, .continuous:
            self = .webtoon
        }
        // Callers that know they are in text mode should set textPaged/textScroll directly.
        _ = textStyle
    }
}
