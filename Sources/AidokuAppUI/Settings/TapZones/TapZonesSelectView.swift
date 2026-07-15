//
//  TapZonesSelectView.swift
//  AidokuAppUI
//

import AidokuReaderKit
import SwiftCrossUI

public struct TapZonesSelectView: View {
    public var services: AppServices

    @State private var selected: String = DefaultTapZones.leftRight.rawValue
    @Environment(\.aidokuTheme) private var theme

    public init(services: AppServices) {
        self.services = services
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Tap Zones")
                .font(.title)
                .padding(theme.contentPadding)

            // Visual preview of the selected zone layout.
            ZStack {
                theme.cardBackground
                tapZonePreview
                Text(title(for: selected))
                    .foregroundColor(theme.secondaryLabel)
            }
            .frame(height: 180)
            .cornerRadius(12)
            .padding(.horizontal, theme.contentPadding)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(DefaultTapZones.allCases, id: \.rawValue) { option in
                        VStack(alignment: .leading, spacing: 0) {
                            Button((selected == option.rawValue ? "● " : "○ ") + title(for: option.rawValue)) {
                                selected = option.rawValue
                                services.settings.setString(option.rawValue, forKey: "Reader.tapZones")
                            }
                            .padding(.horizontal, theme.contentPadding)
                            .padding(.top, 10)
                            Text(detail(for: option))
                                .font(theme.captionFont)
                                .foregroundColor(theme.secondaryLabel)
                                .padding(.horizontal, theme.contentPadding)
                                .padding(.bottom, 10)
                            Divider()
                        }
                    }
                }
            }
        }
        .onAppear {
            selected = services.settings.string(forKey: "Reader.tapZones")
                ?? DefaultTapZones.leftRight.rawValue
        }
    }

    @ViewBuilder
    private var tapZonePreview: some View {
        let zone = DefaultTapZones(rawValue: selected).flatMap(\.tapZone)
            ?? (selected == DefaultTapZones.automatic.rawValue
                ? TapZoneHitTesting.resolveAutomatic(for: .paged)
                : nil)

        if let zone {
            // Simple left/right intensity bars from region coverage.
            HStack(spacing: 0) {
                theme.accent.opacity(regionOpacity(zone: zone, type: .left))
                theme.accent.opacity(0.08)
                theme.accent.opacity(regionOpacity(zone: zone, type: .right))
            }
        } else {
            theme.accent.opacity(0.05)
        }
    }

    private func regionOpacity(zone: TapZone, type: TapZoneRegionType) -> Double {
        zone.regions.contains { $0.type == type } ? 0.35 : 0.05
    }

    private func title(for raw: String) -> String {
        switch DefaultTapZones(rawValue: raw) {
        case .automatic: return "Automatic"
        case .leftRight: return "Left / Right"
        case .lShaped: return "L-Shape"
        case .kindle: return "Kindle"
        case .edge: return "Edge"
        case .disabled: return "Disabled"
        case .none: return raw
        }
    }

    private func detail(for option: DefaultTapZones) -> String {
        switch option {
        case .automatic: return "Pick zones based on reading mode"
        case .leftRight: return "Tap left for previous, right for next"
        case .lShaped: return "L-shaped zones for page turns"
        case .kindle: return "Kindle-style bottom-forward zones"
        case .edge: return "Narrow edge zones only"
        case .disabled: return "No tap zones — use buttons / keys"
        }
    }
}
