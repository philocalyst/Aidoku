//
//  InsightsAndMiscTests.swift
//  AidokuDomainTests
//

import AidokuDomain
import XCTest

final class InsightsAndMiscTests: XCTestCase {
    func testHeatmapEmptyAligned() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 1 // Sunday
        let reference = Date(timeIntervalSince1970: 1_704_067_200) // 2024-01-01 UTC-ish
        let empty = HeatmapData.empty(reference: reference, calendar: calendar)
        XCTAssertFalse(empty.values.isEmpty)
        XCTAssertEqual(empty.total, 0)
        XCTAssertEqual(empty.values.count, HeatmapData.getDaysAndStartDate(reference: reference, calendar: calendar).totalDays)
    }

    func testHeatmapAdd() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        var data = HeatmapData(startDate: start, values: Array(repeating: 0, count: 10))
        let day3 = calendar.date(byAdding: .day, value: 3, to: calendar.startOfDay(for: start))!
        data.add(date: day3, amount: 2, calendar: calendar)
        XCTAssertEqual(data.values[3], 2)
        XCTAssertEqual(data.total, 2)
    }

    func testMonthData() {
        var month = MonthData(january: 1, february: 2)
        XCTAssertEqual(month.value(for: .february), 2)
        month.add(3, to: .march)
        XCTAssertEqual(month.march, 3)
        XCTAssertEqual(month.total, 6)
        XCTAssertEqual(month.maxValue, 3)
    }

    func testStreakMath() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let today = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_704_067_200))
        let days = (0..<5).compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
        let (current, longest) = StreakMath.streaks(activeDays: days, reference: today, calendar: calendar)
        XCTAssertEqual(current, 5)
        XCTAssertEqual(longest, 5)

        // Gap breaks longest
        let sparse = [
            today,
            calendar.date(byAdding: .day, value: -1, to: today)!,
            calendar.date(byAdding: .day, value: -5, to: today)!,
            calendar.date(byAdding: .day, value: -6, to: today)!,
        ]
        let (c2, l2) = StreakMath.streaks(activeDays: sparse, reference: today, calendar: calendar)
        XCTAssertEqual(c2, 2)
        XCTAssertEqual(l2, 2)
    }

    func testInsightsInitWithStats() {
        let data = InsightsData(pagesTotal: 10, pagesMonth: 2, seriesTotal: 1, hoursTotal: 3)
        XCTAssertEqual(data.statsData.count, 3)
        XCTAssertEqual(data.statsData[0].total, 10)
        XCTAssertEqual(data.statsData[0].label(for: 1), "PAGE_SINGULAR")
        XCTAssertEqual(data.statsData[0].label(for: 2), "PAGE_PLURAL")
    }

    func testHistoryGrouping() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let today = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_704_067_200))
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        let chapter = ChapterID(sourceKey: "s", mangaKey: "m", chapterKey: "c")
        let entries = [
            HistoryEntry(chapterID: chapter, date: today.addingTimeInterval(3600)),
            HistoryEntry(chapterID: ChapterID(sourceKey: "s", mangaKey: "m", chapterKey: "c2"), date: yesterday),
        ]
        let sections = HistoryGrouping.sections(from: entries, reference: today, calendar: calendar)
        XCTAssertEqual(sections.map(\.daysAgo), [0, 1])
        XCTAssertEqual(sections[0].entries.count, 1)
    }

    func testSemanticVersion() {
        XCTAssertTrue(SemanticVersion("1.2.0") < SemanticVersion("1.10.0"))
        XCTAssertTrue(SemanticVersion("2.0") == SemanticVersion("2.0.0"))
        XCTAssertTrue(SemanticVersion("1.0.1") > SemanticVersion("1.0.0"))
        XCTAssertEqual(SemanticVersion("1.2.3").description, "1.2.3")
    }

    func testTrackLinkAndStatus() {
        let link = TrackLink(
            id: "99",
            trackerID: "anilist",
            mangaID: MangaID(sourceKey: "s", mangaKey: "m"),
            chapterOffset: 2
        )
        XCTAssertEqual(link.sourceKey, "s")
        XCTAssertEqual(TrackStatus.reading.stringValue, "reading")
        XCTAssertEqual(TrackStatus.defaultStatuses.count, 6)

        let update = TrackUpdate(lastReadChapter: 5, lastReadVolume: 1)
        XCTAssertFalse(update.isEmpty)
        XCTAssertTrue(TrackUpdate().isEmpty)
    }

    func testDownloadProgress() {
        let manga = MangaDTO(id: MangaID(sourceKey: "s", mangaKey: "m"), title: "T")
        let chapter = ChapterDTO(id: ChapterID(sourceKey: "s", mangaKey: "m", chapterKey: "c"))
        var download = Download.from(manga: manga, chapter: chapter)
        download.progress = 5
        download.total = 10
        XCTAssertEqual(download.progressFraction, 0.5, accuracy: 0.001)
        XCTAssertTrue(download.status.isActive)
    }

    func testExternalSourceInfo() throws {
        let listURL = try XCTUnwrap(URL(string: "https://example.com/list/"))
        let info = ExternalSourceInfo(
            id: "ext",
            name: "Ext",
            version: 2,
            iconURL: "icons/ext.png",
            downloadURL: "sources/ext.aix",
            languages: ["en"],
            contentRating: .safe
        ).with(sourceURL: listURL)
        XCTAssertNotNil(info.fileURL)
        XCTAssertNotNil(info.resolvedIconURL)
        let sourceInfo = info.toSourceInfo()
        XCTAssertEqual(sourceInfo.name, "Ext")
        XCTAssertTrue(sourceInfo.isExternal)

        let codable = CodableSourceList(name: "List", sources: [info])
        let sourceList = codable.into(url: listURL)
        XCTAssertEqual(sourceList.name, "List")
        XCTAssertEqual(sourceList.sources.first?.sourceURL, listURL)
    }

    func testReadingSessionDuration() {
        let session = ReadingSession(
            chapterID: ChapterID(sourceKey: "s", mangaKey: "m", chapterKey: "c"),
            pagesRead: 10,
            startDate: Date(timeIntervalSince1970: 0),
            endDate: Date(timeIntervalSince1970: 3600)
        )
        XCTAssertEqual(session.duration, 3600)
        XCTAssertEqual(session.durationHours, 1, accuracy: 0.001)
    }
}
