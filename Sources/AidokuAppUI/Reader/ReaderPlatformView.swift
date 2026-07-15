//
//  ReaderPlatformView.swift
//  AidokuAppUI
//
//  Platform selection for the reader surface:
//    • Apple (iOS / macOS) → AidokuReaderApple
//    • Linux              → AidokuReaderDesktop Gtk path
//    • Windows            → AidokuReaderDesktop WinUI path
//
//  Never imports AndroidBackend / AndroidKit.
//

import AidokuDomain
import AidokuReaderKit
import AidokuReaderDesktop
import Foundation
import SwiftCrossUI

#if os(iOS) || os(macOS) || os(tvOS) || os(visionOS) || targetEnvironment(macCatalyst)
import AidokuReaderApple
#endif

// Re-export ReaderKit page/config types for AppUI call sites.
public typealias AppReaderPage = AidokuReaderKit.ReaderPage
public typealias AppReaderConfiguration = AidokuReaderKit.ReaderConfiguration

/// Which native reader backend AppUI should host.
public enum ReaderPlatformBackend: String, Sendable, Hashable, CaseIterable {
    case appleUIKit
    case appleAppKit
    case gtk
    case winui
    case pureSCUI

    /// Compile-time resolution. Explicitly excludes Android.
    public static var resolved: ReaderPlatformBackend {
        #if os(iOS) || os(tvOS) || os(visionOS)
        return .appleUIKit
        #elseif os(macOS)
        return .appleAppKit
        #elseif targetEnvironment(macCatalyst)
        return .appleUIKit
        #elseif os(Linux)
        return .gtk
        #elseif os(Windows)
        return .winui
        #else
        return .pureSCUI
        #endif
    }

    public var label: String {
        switch self {
        case .appleUIKit: return "UIKit"
        case .appleAppKit: return "AppKit"
        case .gtk: return "Gtk"
        case .winui: return "WinUI"
        case .pureSCUI: return "SCUI"
        }
    }
}

/// Escape hatch for platform-specific reader implementations.
public protocol ReaderPlatformView: View {
    init(
        chapterID: ChapterID,
        pages: [AppReaderPage],
        configuration: AppReaderConfiguration
    )
}

/// Platform-aware reader surface used by `ReaderContainerView`.
///
/// Routing:
/// - **iOS / Catalyst** → `AidokuReaderApple` (UIKit path; SCUI fallback chrome)
/// - **macOS** → `AidokuReaderApple` (AppKit path; SCUI fallback chrome)
/// - **Linux** → `AidokuReaderDesktop` Gtk plan + `DesktopReaderSurfaceView`
/// - **Windows** → `AidokuReaderDesktop` WinUI plan + `DesktopReaderSurfaceView`
///
/// Native `*Representable` types remain available from AidokuReaderApple /
/// AidokuReaderDesktop for hosts that link UIKitBackend / AppKitBackend /
/// GtkBackend / WinUIBackend. AppUI uses portable SCUI surfaces so the shell
/// compiles under DefaultBackend on every supported OS.
public struct PlatformReaderView: View {
    public var chapterID: ChapterID
    public var pages: [AppReaderPage]
    public var configuration: AppReaderConfiguration
    public var backend: ReaderPlatformBackend

    @State private var currentPage: Int = 1

    public init(
        chapterID: ChapterID,
        pages: [AppReaderPage],
        configuration: AppReaderConfiguration,
        backend: ReaderPlatformBackend = .resolved
    ) {
        self.chapterID = chapterID
        self.pages = pages
        self.configuration = configuration
        self.backend = backend
    }

    public var body: some View {
        VStack(spacing: 0) {
            platformBody
        }
    }

    @ViewBuilder
    private var platformBody: some View {
        switch backend {
        case .appleUIKit, .appleAppKit:
            appleBody
        case .gtk:
            desktopBody(preferred: .gtk)
        case .winui:
            desktopBody(preferred: .winui)
        case .pureSCUI:
            desktopBody(preferred: .automatic)
        }
    }

    // MARK: - Apple (AidokuReaderApple)

    @ViewBuilder
    private var appleBody: some View {
        #if os(iOS) || os(macOS) || os(tvOS) || os(visionOS) || targetEnvironment(macCatalyst)
        let request = AppleReaderSurfaceRequest(
            chapterID: chapterID,
            pages: pages,
            configuration: configuration,
            currentPage: currentPage
        )
        // SCUI-compatible surface from AidokuReaderApple. Hosts that want the
        // full UIKit/AppKit representables (PagedReaderRepresentable,
        // WebtoonReaderRepresentable, AppKitScrollReaderRepresentable, …)
        // can embed those types directly when their SCUI backend supports it.
        AppleReaderFallbackView(request: request) { page in
            currentPage = page
        }
        #else
        desktopBody(preferred: .automatic)
        #endif
    }

    // MARK: - Desktop (AidokuReaderDesktop Gtk / WinUI / AppKit plans)

    @ViewBuilder
    private func desktopBody(preferred: DesktopReaderBackend) -> some View {
        // Build the platform plan so Gtk/WinUI/AppKit native hosts can read it;
        // the SCUI view always renders a working reader. `preferred` is kept for
        // diagnostics / future native embedding (Gtk / WinUI / AppKit).
        let plan = DesktopReaderPlatformPlan.make(
            pages: pages,
            configuration: configuration,
            chapterID: chapterID,
            startPage: currentPage
        )
        let _ = (plan, preferred)

        DesktopReaderSurfaceView(
            chapterID: chapterID,
            pages: pages,
            configuration: configuration,
            startPage: currentPage,
            onPageChanged: { page in
                currentPage = page
            }
        )
    }
}

/// Default cross-platform reader surface. Prefer `PlatformReaderView`.
public struct PlaceholderReaderPlatformView: ReaderPlatformView {
    public var chapterID: ChapterID
    public var pages: [AppReaderPage]
    public var configuration: AppReaderConfiguration

    public init(
        chapterID: ChapterID,
        pages: [AppReaderPage],
        configuration: AppReaderConfiguration
    ) {
        self.chapterID = chapterID
        self.pages = pages
        self.configuration = configuration
    }

    public var body: some View {
        PlatformReaderView(
            chapterID: chapterID,
            pages: pages,
            configuration: configuration
        )
    }
}
