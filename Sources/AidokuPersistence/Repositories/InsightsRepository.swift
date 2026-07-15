//
//  InsightsRepository.swift
//  AidokuPersistence
//
//  Parity with CoreDataManager+ReadingSession insights queries.
//

import AidokuDomain
import Foundation
import GRDB

public struct InsightsRepository: Sendable {
    private let dbWriter: any DatabaseWriter

    public init(dbWriter: any DatabaseWriter) {
        self.dbWriter = dbWriter
    }

    public func getAll() throws -> InsightsData {
        try dbWriter.read { db in
            let streaks = try Self.streakLengths(db: db)
            let stats = try Self.basicStats(db: db)
            let chart = try Self.chapterYearlyReadingData(db: db)
            let heatmap = try Self.readingHeatmapData(db: db)
            return InsightsData(
                currentStreak: streaks.current,
                longestStreak: streaks.longest,
                heatmapData: heatmap,
                chartData: chart,
                basicStats: stats
            )
        }
    }

    public func getStreakLengths() throws -> (current: Int, longest: Int) {
        try dbWriter.read { db in
            try Self.streakLengths(db: db)
        }
    }

    public func getBasicStats() throws -> BasicStats {
        try dbWriter.read { db in
            try Self.basicStats(db: db)
        }
    }

    public func getChapterYearlyReadingData() throws -> [YearlyMonthData] {
        try dbWriter.read { db in
            try Self.chapterYearlyReadingData(db: db)
        }
    }

    public func getReadingHeatmapData() throws -> HeatmapData {
        try dbWriter.read { db in
            try Self.readingHeatmapData(db: db)
        }
    }

    // MARK: - Implementations

    static func streakLengths(db: Database, now: Date = .now, calendar: Calendar = .current) throws -> (current: Int, longest: Int) {
        let endDates = try Date.fetchAll(db, sql: "SELECT endDate FROM readingSession")
        let daysSet = Set(endDates.map { calendar.startOfDay(for: $0) })
        let days = Array(daysSet).sorted()

        guard days.count >= 2 else { return (0, 0) }
        var current = 1
        var longest = 1

        for i in 1..<days.count {
            let prev = days[i - 1]
            let curr = days[i]
            let diff = calendar.dateComponents([.day], from: prev, to: curr).day ?? 0
            if diff == 1 {
                current += 1
                longest = max(longest, current)
            } else {
                current = 1
            }
        }

        let today = calendar.startOfDay(for: now)
        let lastDay = days.last!
        let diff = calendar.dateComponents([.day], from: lastDay, to: today).day ?? 0
        let isCurrent = (diff == 0 || diff == 1) && longest >= 2

        return (
            current: isCurrent ? current : 0,
            longest: longest >= 2 ? longest : 0
        )
    }

    static func basicStats(db: Database, now: Date = .now, calendar: Calendar = .current) throws -> BasicStats {
        let rows = try Row.fetchAll(
            db,
            sql: """
                SELECT pagesRead, startDate, endDate, sourceId, mangaId
                FROM readingSession
                """
        )

        let currentYear = calendar.component(.year, from: now)
        let currentMonth = calendar.component(.month, from: now)

        var pagesTotal = 0, pagesMonth = 0, pagesYear = 0
        var durationTotal: Double = 0, durationMonth: Double = 0, durationYear: Double = 0
        var seriesTotal = Set<String>()
        var seriesMonth = Set<String>()
        var seriesYear = Set<String>()

        for row in rows {
            let pagesRead: Int = row["pagesRead"]
            let startDate: Date = row["startDate"]
            let endDate: Date = row["endDate"]
            let sourceId: String = row["sourceId"]
            let mangaId: String = row["mangaId"]

            let duration = endDate.timeIntervalSince(startDate)
            let year = calendar.component(.year, from: endDate)
            let month = calendar.component(.month, from: endDate)
            let seriesKey = "\(sourceId).\(mangaId)"

            pagesTotal += pagesRead
            durationTotal += duration
            seriesTotal.insert(seriesKey)

            if year == currentYear {
                pagesYear += pagesRead
                durationYear += duration
                seriesYear.insert(seriesKey)

                if month == currentMonth {
                    pagesMonth += pagesRead
                    durationMonth += duration
                    seriesMonth.insert(seriesKey)
                }
            }
        }

        return BasicStats(
            pagesTotal: pagesTotal,
            pagesMonth: pagesMonth,
            pagesYear: pagesYear,
            seriesTotal: seriesTotal.count,
            seriesMonth: seriesMonth.count,
            seriesYear: seriesYear.count,
            hoursTotal: Int(durationTotal / 3600),
            hoursMonth: Int(durationMonth / 3600),
            hoursYear: Int(durationYear / 3600)
        )
    }

    static func chapterYearlyReadingData(db: Database, calendar: Calendar = .current) throws -> [YearlyMonthData] {
        let rows = try Row.fetchAll(
            db,
            sql: """
                SELECT
                    s.endDate AS endDate,
                    s.pagesRead AS pagesRead,
                    s.sourceId AS sourceId,
                    s.mangaId AS mangaId,
                    s.chapterId AS chapterId,
                    h.total AS total,
                    h.completed AS completed
                FROM readingSession s
                LEFT JOIN history h
                  ON h.sourceId = s.sourceId AND h.mangaId = s.mangaId AND h.chapterId = s.chapterId
                """
        )

        struct ChapterMonthKey: Hashable {
            let chapterKey: String
            let year: Int
            let month: Int
            let totalPageCount: Int?
            let isCompleted: Bool
        }

        var chapterMonthSessions: [ChapterMonthKey: Int] = [:]

        for row in rows {
            let endDate: Date = row["endDate"]
            let sourceId: String = row["sourceId"]
            let mangaId: String = row["mangaId"]
            let chapterId: String = row["chapterId"]
            let pagesRead: Int = row["pagesRead"]
            let comps = calendar.dateComponents([.year, .month], from: endDate)
            guard let year = comps.year, let month = comps.month else { continue }

            let totalPageCount: Int? = row["total"]
            let completedFlag: Bool? = row["completed"]
            let isCompleted = completedFlag ?? false

            let key = ChapterMonthKey(
                chapterKey: "\(sourceId).\(mangaId).\(chapterId)",
                year: year,
                month: month,
                totalPageCount: totalPageCount,
                isCompleted: isCompleted
            )
            chapterMonthSessions[key, default: 0] += pagesRead
        }

        var yearlyMonthChapters: [Int: [Int: Int]] = [:]
        for (key, totalPagesRead) in chapterMonthSessions {
            let isRead: Bool
            if let totalPageCount = key.totalPageCount, totalPageCount > 0 {
                isRead = totalPagesRead >= totalPageCount
            } else {
                isRead = key.isCompleted
            }
            if isRead {
                yearlyMonthChapters[key.year, default: [:]][key.month, default: 0] += 1
            }
        }

        return yearlyMonthChapters.keys.sorted().map { year in
            var data = MonthData()
            for month in 1...12 {
                data[month] = yearlyMonthChapters[year]?[month] ?? 0
            }
            return YearlyMonthData(year: year, data: data)
        }
    }

    static func readingHeatmapData(db: Database, now: Date = .now, calendar: Calendar = .current) throws -> HeatmapData {
        let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))!
        let (totalDays, startDate) = HeatmapData.daysAndStartDate(now: now, calendar: calendar)

        let rows = try Row.fetchAll(
            db,
            sql: """
                SELECT endDate, sourceId, mangaId, chapterId
                FROM readingSession
                WHERE endDate >= ? AND endDate <= ?
                """,
            arguments: [startDate, startOfTomorrow]
        )

        var dayToHistorySet: [Date: Set<String>] = [:]
        for row in rows {
            let endDate: Date = row["endDate"]
            let sourceId: String = row["sourceId"]
            let mangaId: String = row["mangaId"]
            let chapterId: String = row["chapterId"]
            let day = calendar.startOfDay(for: endDate)
            dayToHistorySet[day, default: []].insert("\(sourceId).\(mangaId).\(chapterId)")
        }

        return HeatmapData(
            startDate: startDate,
            values: (0..<totalDays).map { offset in
                let date = calendar.date(byAdding: .day, value: offset, to: startDate)!
                return dayToHistorySet[date]?.count ?? 0
            }
        )
    }
}
