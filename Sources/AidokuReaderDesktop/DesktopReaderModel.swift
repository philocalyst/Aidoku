//
//  DesktopReaderModel.swift
//  AidokuReaderDesktop
//
//  Shared desktop (Gtk / WinUI / mac AppKit desktop) reader state bridge.
//

import AidokuDomain
import AidokuReaderKit
import Foundation

/// Viewport metrics reported by native scroll surfaces.
public struct DesktopViewport: Sendable, Hashable, Codable {
    public var width: Double
    public var height: Double
    public var contentHeight: Double
    public var scrollOffsetY: Double

    public init(
        width: Double = 0,
        height: Double = 0,
        contentHeight: Double = 0,
        scrollOffsetY: Double = 0
    ) {
        self.width = width
        self.height = height
        self.contentHeight = contentHeight
        self.scrollOffsetY = scrollOffsetY
    }

    public var size: ReaderSize {
        ReaderSize(width: width, height: height)
    }

    public var scrollPosition: Double {
        guard contentHeight > height, contentHeight > 0 else { return 0 }
        return min(max(scrollOffsetY / (contentHeight - height), 0), 1)
    }

    public var approximatePage: Int {
        guard height > 0, contentHeight > 0 else { return 1 }
        let page = Int(floor(scrollOffsetY / height)) + 1
        let maxPage = max(1, Int(ceil(contentHeight / height)))
        return min(max(page, 1), maxPage)
    }
}

/// Desktop-oriented reader model: pure view-model + viewport + page list.
public struct DesktopReaderModel: Sendable, Equatable {
    public var viewModel: ReaderViewModel
    public var viewport: DesktopViewport
    public var pageHeights: [String: Double]
    public var defaultPageAspectRatio: Double

    public init(
        viewModel: ReaderViewModel = ReaderViewModel(),
        viewport: DesktopViewport = DesktopViewport(),
        pageHeights: [String: Double] = [:],
        defaultPageAspectRatio: Double = 1.414
    ) {
        self.viewModel = viewModel
        self.viewport = viewport
        self.pageHeights = pageHeights
        self.defaultPageAspectRatio = defaultPageAspectRatio
    }

    public init(configuration: ReaderConfiguration) {
        self.init(viewModel: ReaderViewModel(configuration: configuration))
    }

    // MARK: - Derived layout

    public var contentPages: [ReaderPage] {
        viewModel.state.contentPages
    }

    public var totalContentHeight: Double {
        contentPages.reduce(0) { partial, page in
            partial + height(for: page) + pageSpacing
        }
    }

    public var pageSpacing: Double {
        viewModel.state.configuration.webtoonPageSpacing
    }

    public var pillarboxScale: Double {
        viewModel.state.configuration.pillarboxActive(viewport: viewport.size)
            ? viewModel.state.configuration.pillarboxScale
            : 1
    }

    public var contentWidth: Double {
        max(viewport.width * pillarboxScale, 1)
    }

    public func height(for page: ReaderPage) -> Double {
        if let cached = pageHeights[page.id] {
            return cached
        }
        if let ratio = page.aspectRatio {
            return contentWidth * ratio
        }
        if page.isTransition {
            return max(viewport.height, 1)
        }
        return contentWidth * defaultPageAspectRatio
    }

    /// Y origin of each content page in document coordinates.
    public func pageOrigins() -> [(page: ReaderPage, y: Double, height: Double)] {
        var y: Double = 0
        var result: [(ReaderPage, Double, Double)] = []
        for page in contentPages {
            let h = height(for: page)
            result.append((page, y, h))
            y += h + pageSpacing
        }
        return result
    }

    public func pageIndex(atDocumentY y: Double) -> Int {
        let origins = pageOrigins()
        guard !origins.isEmpty else { return 1 }
        for (idx, entry) in origins.enumerated() {
            if y < entry.y + entry.height {
                return idx + 1
            }
        }
        return origins.count
    }

    // MARK: - Mutations

    public mutating func apply(_ event: ReaderEvent) {
        viewModel.apply(event)
        // Recompute content height after page loads.
        if case .pagesLoaded = event {
            viewport.contentHeight = totalContentHeight
        }
    }

    public mutating func apply(snapshot: ReaderSessionSnapshot) {
        viewModel.apply(snapshot: snapshot)
        viewport.contentHeight = totalContentHeight
    }

    public mutating func setViewport(_ viewport: DesktopViewport) {
        self.viewport = viewport
        let page = pageIndex(atDocumentY: viewport.scrollOffsetY + viewport.height / 2)
        viewModel.setLocalPage(page, position: viewport.scrollPosition)
    }

    public mutating func setPageHeight(_ height: Double, for pageID: String) {
        pageHeights[pageID] = height
        viewport.contentHeight = totalContentHeight
    }

    public mutating func updateConfiguration(_ configuration: ReaderConfiguration) {
        viewModel.updateConfiguration(configuration)
        viewport.contentHeight = totalContentHeight
    }

    /// Offset to scroll so `page` (1-based) is at the top.
    public func scrollOffset(forPage page: Int) -> Double {
        let origins = pageOrigins()
        guard !origins.isEmpty else { return 0 }
        let idx = min(max(page - 1, 0), origins.count - 1)
        return origins[idx].y
    }

    public func handleTap(atNormalized point: ReaderPoint) -> ReaderNavigationAction {
        viewModel.handleTap(at: point)
    }
}

/// Imperative actions the desktop native surface should perform.
public enum DesktopReaderNativeAction: Sendable, Hashable {
    case scrollTo(offsetY: Double, animated: Bool)
    case reloadPages
    case setBackground(ReaderBackgroundColor)
    case updatePageSpacing(Double)
}
