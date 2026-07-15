//
//  InsightsTests.swift
//  AidokuPersistenceTests
//

import AidokuDomain
import AidokuPersistence
import XCTest

final class InsightsTests: XCTestCase {
    private var db: AppDatabase!

    override func setUpWithError() throws {
        db = try AppDatabase.empty()
    }

    func testBasicStatsAndStreaks() throws {
        let calendar = Calendar(identifier: .gregorian)
        let today = calendar.startOfDay(for: Date())
        let day1 = calendar.date(byAdding: .day, value: -2, to: today)!
        let day2 = calendar.date(byAdding: .day, value: -1, to: today)!
        let day3 = today

        // three consecutive days of reading
        for (offset, day) in [day1, day2, day3].enumerated() {
            try db.readingSession.create(
                chapterId: ChapterID(sourceKey: "s", mangaKey: "m", chapterKey: "c\(offset)"),
                startDate: day,
                endDate: day.addingTimeInterval(3600), // 1 hour
                pagesRead: 10
            )
        }

        let streaks = try db.insights.getStreakLengths()
        XCTAssertGreaterThanOrEqual(streaks.longest, 2)
        XCTAssertGreaterThanOrEqual(streaks.current, 2)

        let stats = try db.insights.getBasicStats()
        XCTAssertEqual(stats.pagesTotal, 30)
        XCTAssertEqual(stats.seriesTotal, 1)
        XCTAssertEqual(stats.hoursTotal, 3)

        let insights = try db.insights.getAll()
        XCTAssertEqual(insights.basicStats.pagesTotal, 30)
        XCTAssertFalse(insights.heatmapData.values.isEmpty)
    }

    func testYearlyChartCountsCompletedChapters() throws {
        let date = Date()
        // history with total pages
        try db.history.setProgress(
            10,
            sourceId: "s",
            mangaId: "m",
            chapterId: "c1",
            totalPages: 10,
            dateRead: date,
            completed: true
        )
        try db.readingSession.create(
            chapterId: ChapterID(sourceKey: "s", mangaKey: "m", chapterKey: "c1"),
            startDate: date.addingTimeInterval(-100),
            endDate: date,
            pagesRead: 10
        )

        let chart = try db.insights.getChapterYearlyReadingData()
        let year = Calendar.current.component(.year, from: date)
        XCTAssertTrue(chart.contains { $0.year == year })
        if let yearData = chart.first(where: { $0.year == year }) {
            let month = Calendar.current.component(.month, from: date)
            XCTAssertEqual(yearData.data[month], 1)
        }
    }

    func testHeatmapHasExpectedLength() throws {
        let heatmap = try db.insights.getReadingHeatmapData()
        let (totalDays, _) = HeatmapData.daysAndStartDate()
        XCTAssertEqual(heatmap.values.count, totalDays)
    }
}
