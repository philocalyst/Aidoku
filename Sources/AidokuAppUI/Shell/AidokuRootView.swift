//
//  AidokuRootView.swift
//  AidokuAppUI
//

import AidokuDomain
import SwiftCrossUI

/// Adaptive application root — phone tabs vs desktop split (macOS / Linux Gtk / Windows WinUI).
public struct AidokuRootView: View {
    private let theme: AidokuTheme

    @State private var router: AppRouter
    @State private var services: AppServices

    @Environment(\.deviceClass) private var deviceClass

    public init(theme: AidokuTheme = .default, services: AppServices? = nil) {
        self.theme = theme
        self._router = State(wrappedValue: AppRouter())
        self._services = State(wrappedValue: services ?? AppServices.bootstrap())
    }

    public var body: some View {
        let path = Binding(
            get: { router.path },
            set: { router.path = $0 }
        )
        Group {
            // Phone: bottom tab shell. Desktop / tablet / TV: NavigationSplitView sidebar.
            // DefaultBackend maps WinUI + Gtk + AppKit to non-phone device classes.
            if deviceClass == .phone {
                MainTabView(path: path, router: router, services: services)
            } else {
                DesktopSplitShell(path: path, router: router, services: services)
            }
        }
        .aidokuTheme(theme)
        .environment(router)
        .environment(services)
    }
}
