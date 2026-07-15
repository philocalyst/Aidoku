//
//  ReaderContainerView.swift
//  AidokuAppUI
//
//  Host chrome for the reader. Picks the platform surface via
//  `PlatformReaderView` (Apple → AidokuReaderApple, Linux → Gtk,
//  Windows → WinUI). No Android path.
//

import AidokuDomain
import AidokuReaderKit
import SwiftCrossUI

public struct ReaderContainerView: View {
    public var chapterID: ChapterID
    public var services: AppServices
    @Binding public var path: NavigationPath

    @State private var pages: [AppReaderPage] = []
    @State private var isLoading = true
    @State private var showSettings = false
    @State private var configuration = AppReaderConfiguration.default
    @State private var errorMessage: String?

    @Environment(\.aidokuTheme) private var theme

    public init(chapterID: ChapterID, services: AppServices, path: Binding<NavigationPath>) {
        self.chapterID = chapterID
        self.services = services
        self._path = path
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Close") {
                    path.removeLast()
                }
                Spacer(minLength: 8)
                Text(chapterID.chapterKey)
                    .font(theme.headlineFont)
                Spacer(minLength: 8)
                Text(ReaderPlatformBackend.resolved.label)
                    .font(theme.captionFont)
                    .foregroundColor(theme.secondaryLabel)
                Button("Settings") {
                    showSettings = true
                }
            }
            .padding(12)
            Divider()

            if isLoading {
                ProgressView("Loading pages…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorMessage {
                ErrorView(message: errorMessage) {
                    await load()
                }
            } else {
                PlatformReaderView(
                    chapterID: chapterID,
                    pages: pages,
                    configuration: configuration
                )
            }
        }
        .task { await load() }
        .sheet(isPresented: $showSettings) {
            readerSettings
        }
    }

    private var readerSettings: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Reader Settings")
                .font(.title2)

            Toggle("Downsample images", isOn: Binding(
                get: { configuration.downsampleImages },
                set: { configuration.downsampleImages = $0 }
            ))
            Toggle("Crop borders", isOn: Binding(
                get: { configuration.cropBorders },
                set: { configuration.cropBorders = $0 }
            ))
            Toggle("Vertical infinite scroll", isOn: Binding(
                get: { configuration.verticalInfiniteScroll },
                set: { configuration.verticalInfiniteScroll = $0 }
            ))

            let modes = ReadingMode.allCases.map(\.rawValue)
            let selection = Binding<String?>(
                get: { configuration.readingMode.rawValue },
                set: { value in
                    if let value, let mode = ReadingMode(rawValue: value) {
                        configuration.readingMode = mode
                    }
                }
            )
            Text("Reading mode")
            Picker(of: modes, selection: selection)

            // Prefer ReaderKit's DefaultTapZones (same type as ReaderConfiguration.tapZones).
            let zones = AidokuReaderKit.DefaultTapZones.allCases.map(\.rawValue)
            let zoneSelection = Binding<String?>(
                get: { configuration.tapZones.rawValue },
                set: { value in
                    if let value, let zone = AidokuReaderKit.DefaultTapZones(rawValue: value) {
                        configuration.tapZones = zone
                    }
                }
            )
            Text("Tap zones")
            Picker(of: zones, selection: zoneSelection)

            Text("Backend: \(ReaderPlatformBackend.resolved.label)")
                .font(theme.captionFont)
                .foregroundColor(theme.secondaryLabel)

            Button("Done") {
                persistConfiguration()
                showSettings = false
            }
            Spacer(minLength: 0)
        }
        .padding(theme.contentPadding)
        .frame(minWidth: 300, minHeight: 320)
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        configuration = loadConfiguration()

        // Prefer downloads / source-backed pages when the service can supply them;
        // fall back to mock content so the shell stays usable offline.
        if let remote = await loadRemotePages() {
            pages = remote
        } else {
            pages = (1...12).map { n in
                AppReaderPage(
                    chapterID: chapterID,
                    index: n - 1,
                    kind: .text,
                    text: "Mock page \(n) for \(chapterID.chapterKey)"
                )
            }
        }
    }

    private func loadConfiguration() -> AppReaderConfiguration {
        var defaults: [String: Any] = [:]
        if let mode = services.settings.string(forKey: "Reader.readingMode") {
            defaults["Reader.readingMode"] = mode
        }
        defaults["Reader.downsampleImages"] = services.settings.bool(forKey: "Reader.downsampleImages")
        defaults["Reader.cropBorders"] = services.settings.bool(forKey: "Reader.cropBorders")
        defaults["Reader.verticalInfiniteScroll"] = services.settings.bool(forKey: "Reader.verticalInfiniteScroll")
        if let zones = services.settings.string(forKey: "Reader.tapZones") {
            defaults["Reader.tapZones"] = zones
        }
        if let bg = services.settings.string(forKey: "Reader.backgroundColor") {
            defaults["Reader.backgroundColor"] = bg
        }
        if let layout = services.settings.string(forKey: "Reader.pagedPageLayout") {
            defaults["Reader.pagedPageLayout"] = layout
        }
        return AppReaderConfiguration.fromDefaults(defaults)
    }

    private func persistConfiguration() {
        services.settings.setString(configuration.readingMode.rawValue, forKey: "Reader.readingMode")
        services.settings.setBool(configuration.downsampleImages, forKey: "Reader.downsampleImages")
        services.settings.setBool(configuration.cropBorders, forKey: "Reader.cropBorders")
        services.settings.setBool(configuration.verticalInfiniteScroll, forKey: "Reader.verticalInfiniteScroll")
        services.settings.setString(configuration.tapZones.rawValue, forKey: "Reader.tapZones")
        services.settings.setString(configuration.backgroundColor.rawValue, forKey: "Reader.backgroundColor")
    }

    /// Hook for host apps that inject a real page source through `AppServices`.
    private func loadRemotePages() async -> [AppReaderPage]? {
        // Future: services.downloads.pages(for:) / sources.getPages(...)
        // Return nil to keep the mock path until those APIs are wired.
        _ = services
        return nil
    }
}
