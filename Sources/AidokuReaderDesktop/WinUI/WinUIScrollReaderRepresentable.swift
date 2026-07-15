//
//  WinUIScrollReaderRepresentable.swift
//  AidokuReaderDesktop
//
//  WinUI ScrollViewer-based webtoon/scroll reader skeleton for Windows.
//

import AidokuReaderKit
import Foundation

#if canImport(SwiftCrossUI)
import SwiftCrossUI
#endif

/// Description of the WinUI scroll reader (compiles without WinUI present).
public struct WinUIScrollReaderDescription: Sendable {
    public var model: DesktopReaderModel
    public var zoomMode: WinUIZoomMode
    public var horizontalScrollMode: WinUIScrollBarMode
    public var verticalScrollMode: WinUIScrollBarMode

    public init(
        model: DesktopReaderModel = DesktopReaderModel(),
        zoomMode: WinUIZoomMode = .disabled,
        horizontalScrollMode: WinUIScrollBarMode = .disabled,
        verticalScrollMode: WinUIScrollBarMode = .auto
    ) {
        self.model = model
        self.zoomMode = zoomMode
        self.horizontalScrollMode = horizontalScrollMode
        self.verticalScrollMode = verticalScrollMode
    }
}

public enum WinUIZoomMode: String, Sendable, Hashable, Codable {
    case disabled
    case enabled
}

public enum WinUIScrollBarMode: String, Sendable, Hashable, Codable {
    case disabled
    case auto
    case hidden
    case visible
}

/// Layout plan for a WinUI ScrollViewer document (StackPanel of images/text).
public struct WinUIScrollDocumentPlan: Sendable, Hashable {
    public struct Item: Sendable, Hashable {
        public var pageID: String
        public var width: Double
        public var height: Double
        public var imageURL: String?
        public var text: String?
        public var isTransition: Bool

        public init(
            pageID: String,
            width: Double,
            height: Double,
            imageURL: String? = nil,
            text: String? = nil,
            isTransition: Bool = false
        ) {
            self.pageID = pageID
            self.width = width
            self.height = height
            self.imageURL = imageURL
            self.text = text
            self.isTransition = isTransition
        }
    }

    public var items: [Item]
    public var contentWidth: Double
    public var contentHeight: Double
    public var spacing: Double
    public var background: ReaderBackgroundColor

    public init(
        items: [Item],
        contentWidth: Double,
        contentHeight: Double,
        spacing: Double,
        background: ReaderBackgroundColor
    ) {
        self.items = items
        self.contentWidth = contentWidth
        self.contentHeight = contentHeight
        self.spacing = spacing
        self.background = background
    }

    public static func build(from model: DesktopReaderModel) -> WinUIScrollDocumentPlan {
        let width = model.contentWidth
        let items: [Item] = model.pageOrigins().map { entry in
            Item(
                pageID: entry.page.id,
                width: width,
                height: entry.height,
                imageURL: entry.page.imageURL,
                text: entry.page.text,
                isTransition: entry.page.isTransition
            )
        }
        return WinUIScrollDocumentPlan(
            items: items,
            contentWidth: width,
            contentHeight: model.totalContentHeight,
            spacing: model.pageSpacing,
            background: model.viewModel.state.configuration.backgroundColor
        )
    }
}

public struct WinUIScrollReaderRepresentable {
    public var description: WinUIScrollReaderDescription
    public var onViewportChanged: (@Sendable (DesktopViewport) -> Void)?
    public var onTap: (@Sendable (ReaderPoint) -> Void)?

    public init(
        description: WinUIScrollReaderDescription,
        onViewportChanged: (@Sendable (DesktopViewport) -> Void)? = nil,
        onTap: (@Sendable (ReaderPoint) -> Void)? = nil
    ) {
        self.description = description
        self.onViewportChanged = onViewportChanged
        self.onTap = onTap
    }

    public init(model: DesktopReaderModel) {
        self.init(description: WinUIScrollReaderDescription(model: model))
    }

    public var documentPlan: WinUIScrollDocumentPlan {
        WinUIScrollDocumentPlan.build(from: description.model)
    }
}

// MARK: - WinUI backend binding

#if canImport(WinUIBackend)
import WinUIBackend
import WinUI
import UWP

/// Owns the WinUI ScrollViewer tree:
/// ScrollViewer → StackPanel → [Image | TextBlock]*
@MainActor
public final class WinUIScrollReaderElementBox {
    public let scrollViewer: WinUI.ScrollViewer
    public let stack: WinUI.StackPanel
    public private(set) var itemElements: [String: WinUI.FrameworkElement] = [:]

    public init() {
        scrollViewer = WinUI.ScrollViewer()
        stack = WinUI.StackPanel()
        stack.orientation = .vertical
        scrollViewer.content = stack
        scrollViewer.horizontalScrollMode = .disabled
        scrollViewer.verticalScrollMode = .enabled
        scrollViewer.zoomMode = .disabled
        scrollViewer.horizontalScrollBarVisibility = .disabled
        scrollViewer.verticalScrollBarVisibility = .auto
    }

    public func apply(plan: WinUIScrollDocumentPlan, description: WinUIScrollReaderDescription) {
        switch description.zoomMode {
        case .disabled: scrollViewer.zoomMode = .disabled
        case .enabled: scrollViewer.zoomMode = .enabled
        }

        scrollViewer.horizontalScrollBarVisibility = mapBar(description.horizontalScrollMode)
        scrollViewer.verticalScrollBarVisibility = mapBar(description.verticalScrollMode)
        scrollViewer.horizontalScrollMode = description.horizontalScrollMode == .disabled ? .disabled : .enabled
        scrollViewer.verticalScrollMode = description.verticalScrollMode == .disabled ? .disabled : .enabled

        stack.spacing = plan.spacing
        stack.children.clear()
        itemElements.removeAll()

        for item in plan.items {
            if let text = item.text, item.isTransition || item.imageURL == nil {
                let block = WinUI.TextBlock()
                block.text = text
                block.textWrapping = .wrap
                block.margin = WinUI.Thickness(left: 24, top: 12, right: 24, bottom: 12)
                stack.children.append(block)
                itemElements[item.pageID] = block
            } else {
                let image = WinUI.Image()
                image.stretch = .uniform
                image.width = plan.contentWidth
                image.height = item.height
                // BitmapSource assignment is performed by the host after PageLoader
                // resolves bytes (WinRT bitmap APIs vary by SDK surface).
                if let urlString = item.imageURL, let url = URL(string: urlString) {
                    // Best-effort URI source; hosts may replace with decoded bitmaps.
                    let bmp = WinUI.BitmapImage()
                    bmp.uriSource = url
                    image.source = bmp
                }
                stack.children.append(image)
                itemElements[item.pageID] = image
            }
        }

        applyBackground(plan.background)
    }

    public func scrollTo(offsetY: Double) {
        _ = scrollViewer.changeView(
            nil,
            offsetY as NSNumber?,
            nil,
            true
        )
    }

    public func currentViewport(plan: WinUIScrollDocumentPlan) -> DesktopViewport {
        DesktopViewport(
            width: scrollViewer.actualWidth,
            height: scrollViewer.actualHeight,
            contentHeight: plan.contentHeight,
            scrollOffsetY: scrollViewer.verticalOffset
        )
    }

    private func mapBar(_ mode: WinUIScrollBarMode) -> WinUI.ScrollBarVisibility {
        switch mode {
        case .disabled: return .disabled
        case .auto: return .auto
        case .hidden: return .hidden
        case .visible: return .visible
        }
    }

    private func applyBackground(_ color: ReaderBackgroundColor) {
        let brush = WinUI.SolidColorBrush()
        switch color {
        case .black:
            brush.color = UWP.Color(a: 255, r: 0, g: 0, b: 0)
        case .white:
            brush.color = UWP.Color(a: 255, r: 255, g: 255, b: 255)
        case .system, .auto:
            brush.color = UWP.Color(a: 255, r: 32, g: 32, b: 32)
        }
        scrollViewer.background = brush
    }
}

extension WinUIScrollReaderRepresentable: WinUIElementRepresentable {
    public func makeWinUIElement(context: Context) -> WinUI.ScrollViewer {
        let box = WinUIScrollReaderElementBox()
        context.coordinator.box = box
        box.apply(plan: documentPlan, description: description)
        return box.scrollViewer
    }

    public func updateWinUIElement(_ element: WinUI.ScrollViewer, context: Context) {
        guard let box = context.coordinator.box else { return }
        box.apply(plan: documentPlan, description: description)
        onViewportChanged?(box.currentViewport(plan: documentPlan))
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    public final class Coordinator {
        var box: WinUIScrollReaderElementBox?
    }
}
#endif
