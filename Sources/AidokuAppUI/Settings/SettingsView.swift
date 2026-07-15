//
//  SettingsView.swift
//  AidokuAppUI
//

import SwiftCrossUI

public struct SettingsView: View {
    public var services: AppServices
    @Binding public var path: NavigationPath

    @State private var store: SettingStore
    @Environment(\.aidokuTheme) private var theme

    public init(services: AppServices, path: Binding<NavigationPath>) {
        self.services = services
        self._path = path
        self._store = State(wrappedValue: SettingStore(service: services.settings))
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Settings")
                .font(.largeTitle)
                .foregroundColor(theme.accent)
                .padding(theme.contentPadding)

            SettingListView(
                settings: SettingsCatalog.root,
                store: store,
                path: $path,
                onButton: { setting in
                    switch setting.key {
                    case "Advanced.clearNetworkCache", "Advanced.clearImageCache":
                        break // Caches are managed by AidokuImages / networking layers.
                    case "Advanced.resetSettings":
                        // Re-seed defaults by rewriting known keys.
                        services.settings.setBool(false, forKey: "General.incognitoMode")
                        services.settings.setBool(true, forKey: "General.useSystemAppearance")
                        services.settings.setBool(true, forKey: "Library.unreadChapterBadges")
                        services.settings.setString("auto", forKey: "Reader.readingMode")
                    default:
                        break
                    }
                }
            )

            // Quick links that have dedicated screens
            VStack(alignment: .leading, spacing: 0) {
                Divider()
                NavigationLink("Migrate Sources", value: Route.migrateSources, path: $path)
                    .padding(.horizontal, theme.contentPadding)
                    .padding(.vertical, 10)
            }
        }
    }
}

public struct SettingsSubpageView: View {
    public var page: SettingPageID
    public var services: AppServices
    @Binding public var path: NavigationPath

    @State private var store: SettingStore
    @Environment(\.aidokuTheme) private var theme

    public init(page: SettingPageID, services: AppServices, path: Binding<NavigationPath>) {
        self.page = page
        self.services = services
        self._path = path
        self._store = State(wrappedValue: SettingStore(service: services.settings))
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(page.title)
                .font(.title)
                .padding(theme.contentPadding)
            SettingListView(
                settings: SettingsCatalog.items(for: page),
                store: store,
                path: $path
            )
        }
    }
}
