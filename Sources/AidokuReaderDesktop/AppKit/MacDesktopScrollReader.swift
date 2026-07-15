//
//  MacDesktopScrollReader.swift
//  AidokuReaderDesktop
//
//  AppKit path for the macOS *desktop* reader surface when hosted outside
//  AidokuReaderApple (e.g. pure desktop shell). Mirrors the Gtk/WinUI scroll
//  structure with NSScrollView + NSStackView.
//

import AidokuReaderKit
import Foundation

#if canImport(SwiftCrossUI)
import SwiftCrossUI
#endif

public struct MacDesktopScrollReaderDescription: Sendable {
    public var model: DesktopReaderModel
    public var showVerticalScroller: Bool

    public init(model: DesktopReaderModel = DesktopReaderModel(), showVerticalScroller: Bool = true) {
        self.model = model
        self.showVerticalScroller = showVerticalScroller
    }
}

public struct MacDesktopScrollDocumentPlan: Sendable, Hashable {
    public struct Row: Sendable, Hashable {
        public var pageID: String
        public var y: Double
        public var width: Double
        public var height: Double
        public var imageURL: String?
        public var text: String?

        public init(
            pageID: String,
            y: Double,
            width: Double,
            height: Double,
            imageURL: String? = nil,
            text: String? = nil
        ) {
            self.pageID = pageID
            self.y = y
            self.width = width
            self.height = height
            self.imageURL = imageURL
            self.text = text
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

    public static func build(from model: DesktopReaderModel) -> MacDesktopScrollDocumentPlan {
        let width = model.contentWidth
        let rows: [Row] = model.pageOrigins().map { entry in
            Row(
                pageID: entry.page.id,
                y: entry.y,
                width: width,
                height: entry.height,
                imageURL: entry.page.imageURL,
                text: entry.page.text
            )
        }
        return MacDesktopScrollDocumentPlan(
            rows: rows,
            contentWidth: width,
            contentHeight: model.totalContentHeight,
            spacing: model.pageSpacing
        )
    }
}

public struct MacDesktopScrollReaderRepresentable {
    public var description: MacDesktopScrollReaderDescription
    public var onViewportChanged: (@Sendable (DesktopViewport) -> Void)?

    public init(
        description: MacDesktopScrollReaderDescription,
        onViewportChanged: (@Sendable (DesktopViewport) -> Void)? = nil
    ) {
        self.description = description
        self.onViewportChanged = onViewportChanged
    }

    public init(model: DesktopReaderModel) {
        self.init(description: MacDesktopScrollReaderDescription(model: model))
    }

    public var documentPlan: MacDesktopScrollDocumentPlan {
        MacDesktopScrollDocumentPlan.build(from: description.model)
    }
}

#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit

#if canImport(AppKitBackend)
import AppKitBackend
#endif

/// NSScrollView → document NSStackView of image/text rows.
@MainActor
public final class MacDesktopScrollReaderView: NSView {
    public let scrollView = NSScrollView()
    public let stackView = NSStackView()
    private var plan = MacDesktopScrollDocumentPlan(rows: [], contentWidth: 0, contentHeight: 0, spacing: 0)
    public var onViewportChanged: ((DesktopViewport) -> Void)?

    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = false
        scrollView.automaticallyAdjustsContentInsets = false
        addSubview(scrollView)

        stackView.orientation = .vertical
        stackView.alignment = .centerX
        stackView.spacing = 0
        scrollView.documentView = stackView

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        scrollView.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(boundsChanged),
            name: NSView.boundsDidChangeNotification,
            object: scrollView.contentView
        )
    }

    public func apply(plan: MacDesktopScrollDocumentPlan, showScroller: Bool) {
        self.plan = plan
        scrollView.hasVerticalScroller = showScroller
        stackView.spacing = CGFloat(plan.spacing)

        stackView.arrangedSubviews.forEach {
            stackView.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        for row in plan.rows {
            if let text = row.text, row.imageURL == nil {
                let label = NSTextField(wrappingLabelWithString: text)
                label.preferredMaxLayoutWidth = plan.contentWidth - 48
                stackView.addArrangedSubview(label)
            } else {
                let imageView = NSImageView()
                imageView.imageScaling = .scaleProportionallyUpOrDown
                imageView.translatesAutoresizingMaskIntoConstraints = false
                imageView.widthAnchor.constraint(equalToConstant: CGFloat(plan.contentWidth)).isActive = true
                imageView.heightAnchor.constraint(equalToConstant: CGFloat(row.height)).isActive = true
                if let urlString = row.imageURL, let url = URL(string: urlString) {
                    Task {
                        if let (data, _) = try? await URLSession.shared.data(from: url) {
                            await MainActor.run { imageView.image = NSImage(data: data) }
                        }
                    }
                }
                stackView.addArrangedSubview(imageView)
            }
        }

        stackView.setFrameSize(
            NSSize(width: plan.contentWidth, height: max(plan.contentHeight, 1))
        )
        emitViewport()
    }

    public func scrollTo(offsetY: Double) {
        let clip = scrollView.contentView
        clip.scroll(to: NSPoint(x: 0, y: offsetY))
        scrollView.reflectScrolledClipView(clip)
        emitViewport()
    }

    @objc private func boundsChanged() {
        emitViewport()
    }

    private func emitViewport() {
        let bounds = scrollView.contentView.bounds
        let viewport = DesktopViewport(
            width: bounds.width,
            height: bounds.height,
            contentHeight: plan.contentHeight,
            scrollOffsetY: bounds.minY
        )
        onViewportChanged?(viewport)
    }
}

#if canImport(AppKitBackend)
extension MacDesktopScrollReaderRepresentable: NSViewRepresentable {
    public func makeNSView(context: Context) -> MacDesktopScrollReaderView {
        let view = MacDesktopScrollReaderView(frame: .zero)
        view.onViewportChanged = { viewport in
            context.coordinator.parent.onViewportChanged?(viewport)
        }
        view.apply(
            plan: documentPlan,
            showScroller: description.showVerticalScroller
        )
        return view
    }

    public func updateNSView(_ view: MacDesktopScrollReaderView, context: Context) {
        context.coordinator.parent = self
        view.onViewportChanged = { viewport in
            context.coordinator.parent.onViewportChanged?(viewport)
        }
        view.apply(
            plan: documentPlan,
            showScroller: description.showVerticalScroller
        )
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    public final class Coordinator {
        var parent: MacDesktopScrollReaderRepresentable
        init(_ parent: MacDesktopScrollReaderRepresentable) { self.parent = parent }
    }
}
#endif
#endif
