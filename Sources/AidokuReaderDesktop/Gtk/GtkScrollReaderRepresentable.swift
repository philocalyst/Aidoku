//
//  GtkScrollReaderRepresentable.swift
//  AidokuReaderDesktop
//
//  Gtk4 ScrolledWindow-based webtoon/scroll reader skeleton for Linux (and
//  GtkBackend on other platforms). Real widget graph; image decode is host-fed.
//

import AidokuReaderKit
import Foundation

#if canImport(SwiftCrossUI)
import SwiftCrossUI
#endif

/// Description of the Gtk scroll reader — usable even when Gtk is unavailable
/// (model + layout math still compile on macOS CI).
public struct GtkScrollReaderDescription: Sendable {
    public var model: DesktopReaderModel
    public var showScrollbars: Bool
    public var kineticScrolling: Bool

    public init(
        model: DesktopReaderModel = DesktopReaderModel(),
        showScrollbars: Bool = true,
        kineticScrolling: Bool = true
    ) {
        self.model = model
        self.showScrollbars = showScrollbars
        self.kineticScrolling = kineticScrolling
    }
}

/// Pure layout plan for a Gtk ScrolledWindow document.
public struct GtkScrollDocumentPlan: Sendable, Hashable {
    public struct Row: Sendable, Hashable {
        public var pageID: String
        public var y: Double
        public var width: Double
        public var height: Double
        public var imageURL: String?
        public var text: String?
        public var isTransition: Bool

        public init(
            pageID: String,
            y: Double,
            width: Double,
            height: Double,
            imageURL: String? = nil,
            text: String? = nil,
            isTransition: Bool = false
        ) {
            self.pageID = pageID
            self.y = y
            self.width = width
            self.height = height
            self.imageURL = imageURL
            self.text = text
            self.isTransition = isTransition
        }
    }

    public var rows: [Row]
    public var contentWidth: Double
    public var contentHeight: Double
    public var spacing: Double

    public init(rows: [Row], contentWidth: Double, contentHeight: Double, spacing: Double) {
        self.rows = rows
        self.contentWidth = contentWidth
        self.contentHeight = contentHeight
        self.spacing = spacing
    }

    public static func build(from model: DesktopReaderModel) -> GtkScrollDocumentPlan {
        let width = model.contentWidth
        let origins = model.pageOrigins()
        let rows: [Row] = origins.map { entry in
            Row(
                pageID: entry.page.id,
                y: entry.y,
                width: width,
                height: entry.height,
                imageURL: entry.page.imageURL,
                text: entry.page.text,
                isTransition: entry.page.isTransition
            )
        }
        return GtkScrollDocumentPlan(
            rows: rows,
            contentWidth: width,
            contentHeight: model.totalContentHeight,
            spacing: model.pageSpacing
        )
    }
}

public struct GtkScrollReaderRepresentable {
    public var description: GtkScrollReaderDescription
    public var onViewportChanged: (@Sendable (DesktopViewport) -> Void)?
    public var onTap: (@Sendable (ReaderPoint) -> Void)?

    public init(
        description: GtkScrollReaderDescription,
        onViewportChanged: (@Sendable (DesktopViewport) -> Void)? = nil,
        onTap: (@Sendable (ReaderPoint) -> Void)? = nil
    ) {
        self.description = description
        self.onViewportChanged = onViewportChanged
        self.onTap = onTap
    }

    public init(model: DesktopReaderModel) {
        self.init(description: GtkScrollReaderDescription(model: model))
    }

    public var documentPlan: GtkScrollDocumentPlan {
        GtkScrollDocumentPlan.build(from: description.model)
    }
}

// MARK: - Gtk backend binding

#if canImport(GtkBackend)
import GtkBackend
import Gtk

/// Holds Gtk widgets for the scroll reader so the representable can update them.
@MainActor
public final class GtkScrollReaderWidgetBox {
    public let scrolled: Gtk.ScrolledWindow
    public let viewport: Gtk.Viewport
    public let box: Gtk.Box
    public private(set) var pageWidgets: [String: Gtk.Widget] = [:]

    public init() {
        scrolled = Gtk.ScrolledWindow()
        viewport = Gtk.Viewport()
        box = Gtk.Box(orientation: .vertical, spacing: 0)
        // Real Gtk structure:
        // ScrolledWindow → Viewport → Box(vertical) → [Picture | Label]*
        scrolled.child = viewport
        viewport.child = box
        scrolled.propagateNaturalWidth = true
        scrolled.propagateNaturalHeight = false
        scrolled.kineticScrolling = true
        scrolled.overlayScrolling = true
    }

    public func apply(plan: GtkScrollDocumentPlan, showScrollbars: Bool, kinetic: Bool) {
        scrolled.kineticScrolling = kinetic
        // Gtk4 uses policy enums; keep both scrollbars automatic when enabled.
        if showScrollbars {
            scrolled.setPolicy(horizontal: .automatic, vertical: .automatic)
        } else {
            scrolled.setPolicy(horizontal: .never, vertical: .never)
        }

        // Rebuild children when the plan changes. Hosts that want recycling can
        // refine this later; the structure is the contract.
        for child in box.children {
            box.remove(child)
        }
        pageWidgets.removeAll()
        box.spacing = Int(plan.spacing)

        for row in plan.rows {
            if let text = row.text, row.isTransition || row.imageURL == nil {
                let label = Gtk.Label(text: text.isEmpty ? " " : text)
                label.wrap = true
                label.justify = .fill
                label.marginStart = 24
                label.marginEnd = 24
                label.marginTop = 12
                label.marginBottom = 12
                box.append(label)
                pageWidgets[row.pageID] = label
            } else {
                let picture = Gtk.Picture()
                picture.canShrink = true
                picture.contentFit = .contain
                // Size request approximates layout until pixel data arrives.
                picture.widthRequest = Int(plan.contentWidth)
                picture.heightRequest = Int(row.height)
                // Actual file/texture load is performed by the host via PageLoader
                // and then `picture.set(pixbuf:)` / paintable assignment.
                box.append(picture)
                pageWidgets[row.pageID] = picture
            }
        }
    }

    public func scrollTo(offsetY: Double) {
        // Gtk4 adjustment is on the scrolled window's vadjustment.
        if let adjustment = scrolled.vAdjustment {
            adjustment.value = offsetY
        }
    }

    public func currentViewport(plan: GtkScrollDocumentPlan) -> DesktopViewport {
        let width = Double(scrolled.allocatedWidth)
        let height = Double(scrolled.allocatedHeight)
        let offset = scrolled.vAdjustment?.value ?? 0
        return DesktopViewport(
            width: width,
            height: height,
            contentHeight: plan.contentHeight,
            scrollOffsetY: offset
        )
    }
}

extension GtkScrollReaderRepresentable: GtkWidgetRepresentable {
    public func makeGtkWidget(context: Context) -> Gtk.ScrolledWindow {
        let box = GtkScrollReaderWidgetBox()
        context.coordinator.box = box
        box.apply(
            plan: documentPlan,
            showScrollbars: description.showScrollbars,
            kinetic: description.kineticScrolling
        )
        // Wire scroll notifications when the backend exposes adjustment signals.
        return box.scrolled
    }

    public func updateGtkWidget(_ widget: Gtk.ScrolledWindow, context: Context) {
        guard let box = context.coordinator.box else { return }
        box.apply(
            plan: documentPlan,
            showScrollbars: description.showScrollbars,
            kinetic: description.kineticScrolling
        )
        let viewport = box.currentViewport(plan: documentPlan)
        onViewportChanged?(viewport)
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    public final class Coordinator {
        var box: GtkScrollReaderWidgetBox?
    }
}
#endif
