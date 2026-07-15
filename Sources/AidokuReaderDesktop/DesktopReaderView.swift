//
//  DesktopReaderView.swift
//  AidokuReaderDesktop
//
//  High-level desktop reader façade: model + platform plan selection.
//

import AidokuDomain
import AidokuReaderKit
import Foundation

/// Which native desktop backend should host the scroll surface.
public enum DesktopReaderBackend: String, Sendable, Hashable, CaseIterable {
    case gtk
    case winui
    case appkit
    case automatic

    /// Best-effort selection from compile-time availability.
    public static var resolved: DesktopReaderBackend {
        #if os(Windows)
        return .winui
        #elseif os(Linux)
        return .gtk
        #elseif os(macOS)
        return .appkit
        #else
        return .gtk
        #endif
    }
}

/// Orchestrates DesktopReaderModel and exposes per-backend representable descriptions.
public struct DesktopReaderController: Sendable {
    public var model: DesktopReaderModel
    public var backend: DesktopReaderBackend

    public init(
        model: DesktopReaderModel = DesktopReaderModel(),
        backend: DesktopReaderBackend = .automatic
    ) {
        self.model = model
        self.backend = backend == .automatic ? .resolved : backend
    }

    public init(configuration: ReaderConfiguration, backend: DesktopReaderBackend = .automatic) {
        self.init(model: DesktopReaderModel(configuration: configuration), backend: backend)
    }

    /// True when the active backend is the Linux Gtk path.
    public var isGtk: Bool { backend == .gtk }
    /// True when the active backend is the Windows WinUI path.
    public var isWinUI: Bool { backend == .winui }
    /// True when the active backend is the macOS AppKit desktop path.
    public var isAppKit: Bool { backend == .appkit }

    // MARK: - Session bridge

    public mutating func apply(_ event: ReaderEvent) {
        model.apply(event)
    }

    public mutating func apply(snapshot: ReaderSessionSnapshot) {
        model.apply(snapshot: snapshot)
    }

    public mutating func setViewport(_ viewport: DesktopViewport) {
        model.setViewport(viewport)
    }

    // MARK: - Representable descriptions

    public var gtkDescription: GtkScrollReaderDescription {
        GtkScrollReaderDescription(model: model)
    }

    public var winUIDescription: WinUIScrollReaderDescription {
        WinUIScrollReaderDescription(model: model)
    }

    public var macDescription: MacDesktopScrollReaderDescription {
        MacDesktopScrollReaderDescription(model: model)
    }

    public var gtkRepresentable: GtkScrollReaderRepresentable {
        GtkScrollReaderRepresentable(description: gtkDescription)
    }

    public var winUIRepresentable: WinUIScrollReaderRepresentable {
        WinUIScrollReaderRepresentable(description: winUIDescription)
    }

    public var macRepresentable: MacDesktopScrollReaderRepresentable {
        MacDesktopScrollReaderRepresentable(description: macDescription)
    }

    /// Native actions implied by the current model (for hosts driving widgets imperatively).
    public func nativeActions(animated: Bool = false) -> [DesktopReaderNativeAction] {
        [
            .setBackground(model.viewModel.state.configuration.backgroundColor),
            .updatePageSpacing(model.pageSpacing),
            .reloadPages,
            .scrollTo(
                offsetY: model.scrollOffset(forPage: model.viewModel.state.currentPage),
                animated: animated
            ),
        ]
    }
}
