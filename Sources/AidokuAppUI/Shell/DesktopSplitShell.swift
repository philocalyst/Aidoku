//
//  DesktopSplitShell.swift
//  AidokuAppUI
//

import SwiftCrossUI

/// Desktop / tablet / TV shell using NavigationSplitView for sidebar tabs.
/// Works on macOS (AppKit), Linux (Gtk), and Windows (WinUI) via SCUI DefaultBackend.
public struct DesktopSplitShell: View {
    @Binding public var path: NavigationPath
    public var router: AppRouter
    public var services: AppServices

    @Environment(\.aidokuTheme) private var theme
    @State private var selectedTab: MainTab? = .library

    public init(path: Binding<NavigationPath>, router: AppRouter, services: AppServices) {
        self._path = path
        self.router = router
        self.services = services
    }

    public var body: some View {
        NavigationSplitView {
            VStack(alignment: .leading, spacing: 0) {
                Text("Aidoku")
                    .font(.title)
                    .foregroundColor(theme.accent)
                    .padding(theme.contentPadding)

                List(MainTab.allCases, id: \.self, selection: $selectedTab) { tab in
                    HStack(spacing: 10) {
                        Text(tab.symbol)
                            .foregroundColor(theme.accent)
                            .frame(width: 24)
                        Text(tab.title)
                    }
                    .padding(.vertical, 4)
                }

                Spacer(minLength: 0)

                Text("SCUI")
                    .font(theme.captionFont)
                    .foregroundColor(theme.tertiaryLabel)
                    .padding(theme.contentPadding)
            }
            .frame(minWidth: 200)
        } detail: {
            NavigationStack(path: $path) {
                detailRoot
            }
            .navigationDestination(for: Route.self) { route in
                RouteDestinationView(route: route, path: $path, services: services, router: router)
            }
        }
        .onChange(of: selectedTab, initial: false) {
            if let selectedTab {
                router.select(selectedTab)
            }
        }
        .onChange(of: router.selectedTab, initial: false) {
            selectedTab = router.selectedTab
        }
    }

    @ViewBuilder
    private var detailRoot: some View {
        switch router.selectedTab {
        case .library:
            LibraryView(services: services, path: $path)
        case .browse:
            BrowseView(services: services, path: $path)
        case .search:
            GlobalSearchView(services: services, path: $path)
        case .history:
            HistoryView(services: services, path: $path)
        case .settings:
            SettingsView(services: services, path: $path)
        }
    }
}
