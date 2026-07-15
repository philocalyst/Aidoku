//
//  ReaderConfiguration.swift
//  AidokuReaderKit
//
//  Complete, platform-agnostic reader settings (mirrors iOS UserDefaults keys).
//

import AidokuDomain
import Foundation

// MARK: - Enumerations

public enum ReaderBackgroundColor: String, Sendable, Hashable, Codable, CaseIterable {
    case system
    case auto
    case white
    case black
}

public enum PagedPageLayout: String, Sendable, Hashable, Codable, CaseIterable {
    case single
    case double
    case auto
}

public enum ReaderOrientation: String, Sendable, Hashable, Codable, CaseIterable {
    case device
    case portrait
    case landscape
}

public enum PillarboxOrientation: String, Sendable, Hashable, Codable, CaseIterable {
    case both
    case portrait
    case landscape
}

public enum TextReaderStyle: String, Sendable, Hashable, Codable, CaseIterable {
    case paged
    case scroll
}

/// Horizontal reading direction derived from `ReadingMode`.
public enum ReadingDirection: String, Sendable, Hashable, Codable, CaseIterable {
    case leftToRight
    case rightToLeft
    case vertical

    public init(mode: ReadingMode) {
        switch mode {
        case .ltr: self = .leftToRight
        case .rtl: self = .rightToLeft
        case .unknown, .vertical, .webtoon, .continuous: self = .vertical
        }
    }

    public var isRTL: Bool { self == .rightToLeft }
}

// MARK: - Configuration

/// Full reader configuration snapshot. Value type — copy & replace to update.
public struct ReaderConfiguration: Sendable, Hashable, Codable, Equatable {
    // General
    public var readingMode: ReadingMode
    public var skipDuplicateChapters: Bool
    public var markDuplicateChapters: Bool
    public var downsampleImages: Bool
    public var upscaleImages: Bool
    public var upscaleMaxHeight: Int
    public var cropBorders: Bool
    public var disableQuickActions: Bool
    public var disableDoubleTap: Bool
    public var liveText: Bool
    public var hideBarsOnSwipe: Bool
    public var backgroundColor: ReaderBackgroundColor
    public var orientation: ReaderOrientation
    public var pagesToPreload: Int
    public var animatePageTransitions: Bool

    // Tap zones
    public var tapZones: DefaultTapZones
    public var invertTapZones: Bool

    // Paged
    public var pagedPageLayout: PagedPageLayout
    public var pagedPageOffset: Bool
    public var splitWideImages: Bool
    public var reverseSplitOrder: Bool

    // Scroll / webtoon
    public var verticalInfiniteScroll: Bool
    public var pillarbox: Bool
    public var pillarboxAmount: Double
    public var pillarboxOrientation: PillarboxOrientation

    // Text reader
    public var textReaderStyle: TextReaderStyle
    public var textFontFamily: String
    public var textFontSize: Double
    public var textLineSpacing: Double
    public var textHorizontalPadding: Double

    public init(
        readingMode: ReadingMode = .rtl,
        skipDuplicateChapters: Bool = true,
        markDuplicateChapters: Bool = true,
        downsampleImages: Bool = false,
        upscaleImages: Bool = false,
        upscaleMaxHeight: Int = 2000,
        cropBorders: Bool = false,
        disableQuickActions: Bool = false,
        disableDoubleTap: Bool = false,
        liveText: Bool = false,
        hideBarsOnSwipe: Bool = false,
        backgroundColor: ReaderBackgroundColor = .black,
        orientation: ReaderOrientation = .device,
        pagesToPreload: Int = 2,
        animatePageTransitions: Bool = true,
        tapZones: DefaultTapZones = .disabled,
        invertTapZones: Bool = false,
        pagedPageLayout: PagedPageLayout = .auto,
        pagedPageOffset: Bool = false,
        splitWideImages: Bool = false,
        reverseSplitOrder: Bool = false,
        verticalInfiniteScroll: Bool = true,
        pillarbox: Bool = false,
        pillarboxAmount: Double = 15,
        pillarboxOrientation: PillarboxOrientation = .both,
        textReaderStyle: TextReaderStyle = .scroll,
        textFontFamily: String = "System",
        textFontSize: Double = 18,
        textLineSpacing: Double = 8,
        textHorizontalPadding: Double = 24
    ) {
        self.readingMode = readingMode
        self.skipDuplicateChapters = skipDuplicateChapters
        self.markDuplicateChapters = markDuplicateChapters
        self.downsampleImages = downsampleImages
        self.upscaleImages = upscaleImages
        self.upscaleMaxHeight = upscaleMaxHeight
        self.cropBorders = cropBorders
        self.disableQuickActions = disableQuickActions
        self.disableDoubleTap = disableDoubleTap
        self.liveText = liveText
        self.hideBarsOnSwipe = hideBarsOnSwipe
        self.backgroundColor = backgroundColor
        self.orientation = orientation
        self.pagesToPreload = max(0, pagesToPreload)
        self.animatePageTransitions = animatePageTransitions
        self.tapZones = tapZones
        self.invertTapZones = invertTapZones
        self.pagedPageLayout = pagedPageLayout
        self.pagedPageOffset = pagedPageOffset
        self.splitWideImages = splitWideImages
        self.reverseSplitOrder = reverseSplitOrder
        self.verticalInfiniteScroll = verticalInfiniteScroll
        self.pillarbox = pillarbox
        self.pillarboxAmount = min(max(pillarboxAmount, 0), 50)
        self.pillarboxOrientation = pillarboxOrientation
        self.textReaderStyle = textReaderStyle
        self.textFontFamily = textFontFamily
        self.textFontSize = textFontSize
        self.textLineSpacing = textLineSpacing
        self.textHorizontalPadding = textHorizontalPadding
    }

    // MARK: - Derived

    public var direction: ReadingDirection {
        ReadingDirection(mode: readingMode)
    }

    public var isPagedMode: Bool {
        readingMode.isPaged
    }

    public var isScrollMode: Bool {
        readingMode.isScroll
    }

    public var readerKind: ReaderKind {
        switch readingMode {
        case .rtl, .ltr, .vertical:
            return .paged
        case .unknown, .webtoon, .continuous:
            return .webtoon
        }
    }

    public var textReaderKind: ReaderKind {
        textReaderStyle == .paged ? .textPaged : .textScroll
    }

    /// Spacing between webtoon pages (0 for pure webtoon, gap for continuous).
    public var webtoonPageSpacing: Double {
        readingMode == .webtoon ? 0 : 15
    }

    /// Effective tap zone for the active surface.
    public func effectiveTapZone(isText: Bool = false) -> TapZone? {
        let kind = isText ? textReaderKind : readerKind
        return TapZoneHitTesting.effectiveZone(preset: tapZones, readerKind: kind)
    }

    /// Whether double-page spreads should be used for the given viewport.
    public func usesDoublePages(viewport: ReaderSize) -> Bool {
        switch pagedPageLayout {
        case .single: return false
        case .double: return true
        case .auto: return viewport.isLandscape
        }
    }

    /// Whether pillarbox should apply for the given viewport orientation.
    public func pillarboxActive(viewport: ReaderSize) -> Bool {
        guard pillarbox else { return false }
        switch pillarboxOrientation {
        case .both: return true
        case .portrait: return viewport.isPortrait
        case .landscape: return viewport.isLandscape
        }
    }

    /// Width scale factor when pillarbox is active (e.g. 0.85 for 15% inset).
    public var pillarboxScale: Double {
        max(0.5, (100 - pillarboxAmount) / 100)
    }

    public static let `default` = ReaderConfiguration()
}

// MARK: - UserDefaults bridge (optional, for host apps that still use UD)

public extension ReaderConfiguration {
    /// Build a configuration from a defaults dictionary (keys match classic Aidoku).
    static func fromDefaults(_ defaults: [String: Any], readingMode: ReadingMode? = nil) -> ReaderConfiguration {
        var config = ReaderConfiguration.default

        if let readingMode {
            config.readingMode = readingMode
        } else if let raw = defaults["Reader.readingMode"] as? String,
                  let mode = ReadingMode(rawValue: raw) {
            config.readingMode = mode
        }

        if let v = defaults["Reader.skipDuplicateChapters"] as? Bool { config.skipDuplicateChapters = v }
        if let v = defaults["Reader.markDuplicateChapters"] as? Bool { config.markDuplicateChapters = v }
        if let v = defaults["Reader.downsampleImages"] as? Bool { config.downsampleImages = v }
        if let v = defaults["Reader.upscaleImages"] as? Bool { config.upscaleImages = v }
        if let v = defaults["Reader.upscaleMaxHeight"] as? Int { config.upscaleMaxHeight = v }
        if let v = defaults["Reader.cropBorders"] as? Bool { config.cropBorders = v }
        if let v = defaults["Reader.disableQuickActions"] as? Bool { config.disableQuickActions = v }
        if let v = defaults["Reader.disableDoubleTap"] as? Bool { config.disableDoubleTap = v }
        if let v = defaults["Reader.liveText"] as? Bool { config.liveText = v }
        if let v = defaults["Reader.hideBarsOnSwipe"] as? Bool { config.hideBarsOnSwipe = v }
        if let v = defaults["Reader.backgroundColor"] as? String,
           let color = ReaderBackgroundColor(rawValue: v) {
            config.backgroundColor = color
        }
        if let v = defaults["Reader.orientation"] as? String,
           let orientation = ReaderOrientation(rawValue: v) {
            config.orientation = orientation
        }
        if let v = defaults["Reader.pagesToPreload"] as? Int { config.pagesToPreload = v }
        if let v = defaults["Reader.animatePageTransitions"] as? Bool { config.animatePageTransitions = v }
        if let v = defaults["Reader.tapZones"] as? String,
           let zones = DefaultTapZones(rawValue: v) {
            config.tapZones = zones
        }
        if let v = defaults["Reader.invertTapZones"] as? Bool { config.invertTapZones = v }
        if let v = defaults["Reader.pagedPageLayout"] as? String,
           let layout = PagedPageLayout(rawValue: v) {
            config.pagedPageLayout = layout
        }
        if let v = defaults["Reader.pagedPageOffset"] as? Bool { config.pagedPageOffset = v }
        if let v = defaults["Reader.splitWideImages"] as? Bool { config.splitWideImages = v }
        if let v = defaults["Reader.reverseSplitOrder"] as? Bool { config.reverseSplitOrder = v }
        if let v = defaults["Reader.verticalInfiniteScroll"] as? Bool { config.verticalInfiniteScroll = v }
        if let v = defaults["Reader.pillarbox"] as? Bool { config.pillarbox = v }
        if let v = defaults["Reader.pillarboxAmount"] as? Double { config.pillarboxAmount = v }
        if let v = defaults["Reader.pillarboxAmount"] as? Int { config.pillarboxAmount = Double(v) }
        if let v = defaults["Reader.pillarboxOrientation"] as? String,
           let o = PillarboxOrientation(rawValue: v) {
            config.pillarboxOrientation = o
        }
        if let v = defaults["Reader.textReaderStyle"] as? String,
           let style = TextReaderStyle(rawValue: v) {
            config.textReaderStyle = style
        }
        if let v = defaults["Reader.textFontFamily"] as? String { config.textFontFamily = v }
        if let v = defaults["Reader.textFontSize"] as? Double { config.textFontSize = v }
        if let v = defaults["Reader.textFontSize"] as? Int { config.textFontSize = Double(v) }
        if let v = defaults["Reader.textLineSpacing"] as? Double { config.textLineSpacing = v }
        if let v = defaults["Reader.textLineSpacing"] as? Int { config.textLineSpacing = Double(v) }
        if let v = defaults["Reader.textHorizontalPadding"] as? Double { config.textHorizontalPadding = v }
        if let v = defaults["Reader.textHorizontalPadding"] as? Int { config.textHorizontalPadding = Double(v) }

        return config
    }
}
