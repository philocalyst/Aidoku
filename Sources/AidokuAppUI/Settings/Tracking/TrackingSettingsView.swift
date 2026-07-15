//
//  TrackingSettingsView.swift
//  AidokuAppUI
//

import SwiftCrossUI

public struct TrackingSettingsView: View {
    public var services: AppServices

    @State private var trackers: [TrackerSummary] = []
    @Environment(\.aidokuTheme) private var theme

    public init(services: AppServices) {
        self.services = services
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Tracking")
                .font(.title)
                .padding(theme.contentPadding)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(trackers, id: \.id) { tracker in
                        VStack(spacing: 0) {
                            HStack {
                                SourceIconView(name: tracker.name, size: 36)
                                Text(tracker.name)
                                Spacer(minLength: 0)
                                if tracker.isLoggedIn {
                                    BadgeView(text: "ON", style: .success)
                                    Button("Log Out") {
                                        Task {
                                            try? await services.tracking.logout(trackerID: tracker.id)
                                            await load()
                                        }
                                    }
                                } else {
                                    Button("Log In") {
                                        Task {
                                            try? await services.tracking.login(trackerID: tracker.id)
                                            await load()
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, theme.contentPadding)
                            .padding(.vertical, 10)
                            Divider()
                        }
                    }
                }
            }
        }
        .task { await load() }
    }

    private func load() async {
        trackers = (try? await services.tracking.trackers()) ?? []
    }
}
