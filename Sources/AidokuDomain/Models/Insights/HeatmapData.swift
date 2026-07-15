//
//  HeatmapData.swift
//  AidokuDomain
//

import Foundation

/// Daily reading activity values for a contribution-style heatmap.
public struct HeatmapData: Hashable, Codable, Sendable {
    public var startDate: Date
    public var values: [Int]

    public init(startDate: Date, values: [Int]) {
        self.startDate = startDate
        self.values = values
    }

    public var maxValue: Int { values.max() ?? 0 }
    public var total: Int { values.reduce(0, +) }

    /// Align a ~365-day window to the calendar's first weekday.
    public static func getDaysAndStartDate(
        reference: Date = .now,
        calendar: Calendar = .current
    ) -> (totalDays: Int, startDate: Date) {
        let today = calendar.startOfDay(for: reference)
        let initialStartDate = calendar.date(byAdding: .day, value: -364, to: today) ?? today

        let weekday = calendar.component(.weekday, from: initialStartDate)
        let firstWeekday = calendar.firstWeekday
        let daysToSubtract = (weekday - firstWeekday + 7) % 7
        let alignedStartDate = calendar.date(byAdding: .day, value: -daysToSubtract, to: initialStartDate)
            ?? initialStartDate

        let totalDays = 365 + daysToSubtract
        return (totalDays, alignedStartDate)
    }

    public static func empty(
        reference: Date = .now,
        calendar: Calendar = .current
    ) -> HeatmapData {
        let (totalDays, startDate) = getDaysAndStartDate(reference: reference, calendar: calendar)
        return HeatmapData(startDate: startDate, values: Array(repeating: 0, count: totalDays))
    }

    /// Increment the bucket for `date` by `amount` (clamped into range).
    public mutating func add(date: Date, amount: Int = 1, calendar: Calendar = .current) {
        let day = calendar.startOfDay(for: date)
        let start = calendar.startOfDay(for: startDate)
        guard let offset = calendar.dateComponents([.day], from: start, to: day).day,
              offset >= 0, offset < values.count
        else { return }
        values[offset] += amount
    }
}
