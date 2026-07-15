//
//  InsightsView.swift
//  AidokuAppUI
//

import SwiftCrossUI

public struct InsightsView: View {
    public var services: AppServices

    @State private var insights = ReadingInsightsDTO()
    @State private var isLoading = false

    @Environment(\.aidokuTheme) private var theme

    public init(services: AppServices) {
        self.services = services
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: theme.sectionSpacing) {
                Text("Insights")
                    .font(.title)
                    .foregroundColor(theme.accent)

                if isLoading {
                    ProgressView()
                } else {
                    statsGrid
                    monthlyChart
                    Text("Streak: \(insights.streakDays) days")
                        .font(theme.headlineFont)
                }
            }
            .padding(theme.contentPadding)
        }
        .task {
            isLoading = true
            insights = (try? await services.insights.loadInsights()) ?? ReadingInsightsDTO()
            isLoading = false
        }
    }

    private var statsGrid: some View {
        HStack(spacing: 12) {
            statCard(title: "Chapters", value: "\(insights.totalChaptersRead)")
            statCard(title: "Pages", value: "\(insights.totalPagesRead)")
            statCard(title: "Days", value: "\(insights.readingDays)")
        }
    }

    private func statCard(title: String, value: String) -> some View {
        VStack(spacing: 6) {
            Text(value)
                .font(.title2)
                .foregroundColor(theme.accent)
            Text(title)
                .font(theme.captionFont)
                .foregroundColor(theme.secondaryLabel)
        }
        .frame(maxWidth: .infinity)
        .padding(12)
        .background(theme.cardBackground)
        .cornerRadius(10)
    }

    private var monthlyChart: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("This Year")
                .font(theme.headlineFont)
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(Array(insights.monthlyCounts.enumerated()), id: \.offset) { _, count in
                    let maxValue = max(insights.monthlyCounts.max() ?? 1, 1)
                    let height = 20.0 + (120.0 * (Double(count) / Double(maxValue)))
                    theme.accent.opacity(0.75)
                        .frame(maxWidth: .infinity, minHeight: height, maxHeight: height)
                        .cornerRadius(3)
                }
            }
            .frame(height: 140)
        }
        .padding(12)
        .background(theme.cardBackground)
        .cornerRadius(10)
    }
}
