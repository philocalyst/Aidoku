//
//  DoublePageLayout.swift
//  AidokuReaderKit
//
//  Pure double-page spread pairing (mirrors iOS ReaderDoublePageViewController math).
//

import Foundation

/// One slot in a paged reader: single page or a two-page spread.
public enum DoublePageSlot: Sendable, Hashable {
    case single(Int)
    /// Left/right content page indices (1-based content indices).
    case spread(leading: Int, trailing: Int)

    /// First content page shown in this slot (1-based).
    public var primaryPage: Int {
        switch self {
        case .single(let page): return page
        case .spread(let leading, _): return leading
        }
    }

    /// All content pages covered by this slot.
    public var pages: [Int] {
        switch self {
        case .single(let page): return [page]
        case .spread(let leading, let trailing): return [leading, trailing]
        }
    }

    public var isSpread: Bool {
        if case .spread = self { return true }
        return false
    }
}

/// Direction for laying out a double-page spread.
public enum DoublePageDirection: String, Sendable, Hashable, Codable {
    case leftToRight
    case rightToLeft

    public init(direction: ReadingDirection) {
        switch direction {
        case .rightToLeft: self = .rightToLeft
        case .leftToRight, .vertical: self = .leftToRight
        }
    }
}

/// Pure double-page pairing for a content page count.
public enum DoublePageLayout: Sendable {
    /// Build ordered slots for a paged reader.
    ///
    /// - Parameters:
    ///   - totalPages: Number of content pages (1-based count).
    ///   - offset: When true, page 1 is alone (cover), then 2–3, 4–5, …
    ///   - forceSingle: When true, every page is a single slot.
    public static func slots(
        totalPages: Int,
        offset: Bool = false,
        forceSingle: Bool = false
    ) -> [DoublePageSlot] {
        guard totalPages > 0 else { return [] }
        if forceSingle {
            return (1...totalPages).map { .single($0) }
        }

        var result: [DoublePageSlot] = []
        var page = 1

        if offset {
            result.append(.single(1))
            page = 2
        }

        while page <= totalPages {
            if page + 1 <= totalPages {
                result.append(.spread(leading: page, trailing: page + 1))
                page += 2
            } else {
                result.append(.single(page))
                page += 1
            }
        }
        return result
    }

    /// Resolve slots from a full configuration + viewport.
    public static func slots(
        totalPages: Int,
        configuration: ReaderConfiguration,
        viewport: ReaderSize
    ) -> [DoublePageSlot] {
        let useDouble = configuration.usesDoublePages(viewport: viewport)
        return slots(
            totalPages: totalPages,
            offset: configuration.pagedPageOffset,
            forceSingle: !useDouble
        )
    }

    /// Find the slot index (0-based) that contains a 1-based content page.
    public static func slotIndex(containing page: Int, in slots: [DoublePageSlot]) -> Int? {
        slots.firstIndex { $0.pages.contains(page) }
    }

    /// Visual order of pages in a spread for the reading direction.
    /// For RTL, trailing is drawn on the left.
    public static func visualOrder(
        leading: Int,
        trailing: Int,
        direction: DoublePageDirection
    ) -> (left: Int, right: Int) {
        switch direction {
        case .leftToRight:
            return (leading, trailing)
        case .rightToLeft:
            return (trailing, leading)
        }
    }
}
