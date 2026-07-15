//
//  RouteDestinationView.swift
//  AidokuAppUI
//

import AidokuDomain
import SwiftCrossUI

/// Maps `Route` values to concrete screens.
public struct RouteDestinationView: View {
    public var route: Route
    @Binding public var path: NavigationPath
    public var services: AppServices
    public var router: AppRouter

    public init(
        route: Route,
        path: Binding<NavigationPath>,
        services: AppServices,
        router: AppRouter
    ) {
        self.route = route
        self._path = path
        self.services = services
        self.router = router
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            navigationChrome
            destination
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private var navigationChrome: some View {
        VStack(spacing: 0) {
            HStack {
                Button("← Back") {
                    path.removeLast()
                }
                Spacer(minLength: 8)
                Text(route.title)
                    .font(.headline)
                Spacer(minLength: 8)
            }
            .padding(12)
            Divider()
        }
    }

    @ViewBuilder
    private var destination: some View {
        switch route {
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

        case .sourceHome(let sourceKey):
            SourceHomeView(sourceKey: sourceKey, services: services, path: $path)
        case .addSource:
            AddSourceView(services: services, path: $path)
        case .komgaSetup:
            KomgaSetupView(path: $path)
        case .kavitaSetup:
            KavitaSetupView(path: $path)
        case .suwayomiSetup:
            SuwayomiSetupView(path: $path)
        case .localSetup:
            LocalSetupView(path: $path)

        case .manga(let id):
            MangaDetailView(mangaID: id, services: services, path: $path)
        case .chapterList(let id):
            ChapterListView(mangaID: id, services: services, path: $path)
        case .reader(let chapterID):
            ReaderContainerView(chapterID: chapterID, services: services, path: $path)

        case .settingsPage(let page):
            SettingsPageDestination(page: page, services: services, path: $path)
        case .backups:
            BackupsView(services: services, path: $path)
        case .backupCreate:
            BackupCreateView(services: services, path: $path)
        case .downloads:
            DownloadsView(services: services, path: $path)
        case .downloadedManga:
            DownloadedMangaView(services: services, path: $path)
        case .categories:
            CategoriesView(services: services, path: $path)
        case .insights:
            InsightsView(services: services)
        case .tracking:
            TrackingSettingsView(services: services)
        case .about:
            AboutView()
        case .tapZones:
            TapZonesSelectView(services: services)
        case .sourceLists:
            SourceListsView(services: services)

        case .migrateSources:
            MigrateSourcesView(services: services, path: $path)
        case .migrateSelectSeries(let sourceKey):
            MigrateSelectSeriesView(sourceKey: sourceKey, services: services, path: $path)
        case .migrateSelectDestination(let manga):
            MigrateSelectDestinationView(mangaID: manga, services: services, path: $path)
        case .migrateResults:
            MigrateResultsView(path: $path)
        }
    }
}

public struct SettingsPageDestination: View {
    public var page: SettingPageID
    public var services: AppServices
    @Binding public var path: NavigationPath

    public var body: some View {
        switch page {
        case .backups:
            BackupsView(services: services, path: $path)
        case .downloads:
            DownloadsView(services: services, path: $path)
        case .categories:
            CategoriesView(services: services, path: $path)
        case .insights:
            InsightsView(services: services)
        case .tracking:
            TrackingSettingsView(services: services)
        case .about:
            AboutView()
        case .tapZones:
            TapZonesSelectView(services: services)
        case .sourceLists:
            SourceListsView(services: services)
        case .appearance, .library, .reader, .icloud, .advanced, .filterGroups:
            SettingsSubpageView(page: page, services: services, path: $path)
        }
    }
}
