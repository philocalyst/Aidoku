//
//  InsightsData.swift
//  AidokuDomain
//

import Foundation

/// Aggregated reading insights snapshot (pure data; no persistence).
public struct InsightsData: Hashable, Codable, Sendable {
    public var currentStreak: Int
    public var longestStreak: Int
    public var heatmapData: HeatmapData
    public var chartData: [YearlyMonthData]
    public var statsData: [SmallStatData]

    public init(
        currentStreak: Int = 0,
        longestStreak: Int = 0,
        heatmapData: HeatmapData = .empty(),
        chartData: [YearlyMonthData] = [],
        statsData: [SmallStatData] = []
    ) {
        self.currentStreak = currentStreak
        self.longestStreak = longestStreak
        self.heatmapData = heatmapData
        self.chartData = chartData
        self.statsData = statsData
    }

    public init(
        currentStreak: Int = 0,
        longestStreak: Int = 0,
        heatmapData: HeatmapData = .empty(),
        chartData: [YearlyMonthData] = [],
        pagesTotal: Int = 0,
        pagesMonth: Int = 0,
        pagesYear: Int = 0,
        seriesTotal: Int = 0,
        seriesMonth: Int = 0,
        seriesYear: Int = 0,
        hoursTotal: Int = 0,
        hoursMonth: Int = 0,
        hoursYear: Int = 0
    ) {
        self.currentStreak = currentStreak
        self.longestStreak = longestStreak
        self.heatmapData = heatmapData
        self.chartData = chartData
        self.statsData = [
            SmallStatData(
                total: pagesTotal,
                thisMonth: pagesMonth,
                thisYear: pagesYear,
                subtitle: "PAGE_PLURAL",
                singularSubtitle: "PAGE_SINGULAR"
            ),
            SmallStatData(
                total: seriesTotal,
                thisMonth: seriesMonth,
                thisYear: seriesYear,
                subtitle: "SERIES_PLURAL",
                singularSubtitle: "SERIES_SINGULAR"
            ),
            SmallStatData(
                total: hoursTotal,
                thisMonth: hoursMonth,
                thisYear: hoursYear,
                subtitle: "HOUR_PLURAL",
                singularSubtitle: "HOUR_SINGULAR"
            ),
        ]
    }
}

/// Pure streak calculation from a set of active calendar days (sorted optional).
public enum StreakMath: Sendable {
    /// - Parameters:
    ///   - activeDays: Start-of-day dates that had reading activity.
    ///   - reference: "Today" for current-streak anchoring.
    /// - Returns: `(currentStreak, longestStreak)`.
    public static func streaks(
        activeDays: [Date],
        reference: Date = .now,
        calendar: Calendar = .current
    ) -> (current: Int, longest: Int) {
        let unique = Set(activeDays.map { calendar.startOfDay(for: $0) })
        guard !unique.isEmpty else { return (0, 0) }

        let sorted = unique.sorted()
        var longest = 1
        var run = 1
        for i in 1..<sorted.count {
            let prev = sorted[i - 1]
            let cur = sorted[i]
            let gap = calendar.dateComponents([.day], from: prev, to: cur).day ?? 0
            if gap == 1 {
                run += 1
                longest = max(longest, run)
            } else {
                run = 1
            }
        }

        // Current streak: consecutive days ending at reference (or yesterday if today empty).
        let today = calendar.startOfDay(for: reference)
        var current = 0
        var cursor = today
        if !unique.contains(today) {
            // Allow streak to continue if last active day was yesterday.
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today),
                  unique.contains(yesterday)
            else { return (0, longest) }
            cursor = yesterday
        }
        while unique.contains(cursor) {
            current += 1
            guard let prev = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return (current, max(longest, current))
    }
}
