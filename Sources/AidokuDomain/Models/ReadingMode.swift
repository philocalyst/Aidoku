//
//  ReadingMode.swift
//  AidokuDomain
//

/// Reader layout / page-turn mode (platform-agnostic).
///
/// String raw values are used in settings / UI pickers.
/// `storageValue` maps to legacy `MangaViewer` Int storage for backups.
public enum ReadingMode: String, Codable, Sendable, CaseIterable, Hashable {
    case unknown
    case rtl
    case ltr
    case vertical
    case webtoon
    /// Continuous vertical scroll (extension beyond legacy viewer).
    case continuous

    public var isPaged: Bool {
        switch self {
        case .rtl, .ltr, .vertical: true
        case .unknown, .webtoon, .continuous: false
        }
    }

    public var isScroll: Bool {
        switch self {
        case .webtoon, .continuous: true
        case .unknown, .rtl, .ltr, .vertical: false
        }
    }

    public var isRightToLeft: Bool { self == .rtl }

    public var stringValue: String { rawValue }

    public init?(stringValue: String) {
        switch stringValue {
        case "unknown", "default": self = .unknown
        case "rtl", "rightToLeft", "right-to-left": self = .rtl
        case "ltr", "leftToRight", "left-to-right": self = .ltr
        case "vertical": self = .vertical
        case "webtoon", "scroll": self = .webtoon
        case "continuous": self = .continuous
        default:
            self.init(rawValue: stringValue)
        }
    }

    /// Legacy `MangaViewer` / backup Int: unknown=0, rtl=1, ltr=2, vertical=3, webtoon=4, continuous=5.
    public var storageValue: Int {
        switch self {
        case .unknown: 0
        case .rtl: 1
        case .ltr: 2
        case .vertical: 3
        case .webtoon: 4
        case .continuous: 5
        }
    }

    public init(storageValue: Int) {
        switch storageValue {
        case 1: self = .rtl
        case 2: self = .ltr
        case 3: self = .vertical
        case 4: self = .webtoon
        case 5: self = .continuous
        default: self = .unknown
        }
    }
}
