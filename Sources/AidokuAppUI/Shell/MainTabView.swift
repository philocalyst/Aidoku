//
//  MainTabView.swift
//  AidokuAppUI
//

import SwiftCrossUI

/// Phone-oriented bottom tab shell with a per-tab NavigationStack.
public struct MainTabView: View {
    @Binding public var path: NavigationPath
    public var router: AppRouter
    public var services: AppServices

    @Environment(\.aidokuTheme) private var theme

    public init(path: Binding<NavigationPath>, router: AppRouter, services: AppServices) {
        self._path = path
        self.router = router
        self.services = services
    }

    public var body: some View {
        VStack(spacing: 0) {
            NavigationStack(path: $path) {
                tabRoot
                    .padding(.bottom, 4)
            }
            .navigationDestination(for: Route.self) { route in
                RouteDestinationView(route: route, path: $path, services: services, router: router)
            }

            Divider()
            tabBar
        }
    }

    @ViewBuilder
    private var tabRoot: some View {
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

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(MainTab.allCases, id: \.id) { tab in
                Button("\(tab.symbol)\n\(tab.title)") {
                    router.select(tab)
                }
                .foregroundColor(router.selectedTab == tab ? theme.accent : theme.secondaryLabel)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
        }
        .padding(.horizontal, 4)
        .background(theme.cardBackground)
    }
}
