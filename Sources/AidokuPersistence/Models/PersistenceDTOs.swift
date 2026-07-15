//
//  PersistenceDTOs.swift
//  AidokuPersistence
//
//  Persistence-local value types for entities not yet fully modeled in AidokuDomain.
//  Domain types (MangaDTO, ChapterDTO, LibraryEntry, identifiers) are preferred when available.
//

import AidokuDomain
import Foundation

// MARK: - Edited keys (mirrors Shared/Models/EditedKeys.swift)

/// Bit flags for user-edited manga fields. Wire-compatible with Core Data `editedKeys`.
public struct EditedKeys: OptionSet, Codable, Sendable, Hashable {
    public let rawValue: Int32

    public init(rawValue: Int32) {
        self.rawValue = rawValue
    }

    public static let title = Self(rawValue: 1 << 0)
    public static let authors = Self(rawValue: 1 << 1)
    public static let artists = Self(rawValue: 1 << 2)
    public static let description = Self(rawValue: 1 << 3)
    public static let tags = Self(rawValue: 1 << 4)
    public static let cover = Self(rawValue: 1 << 5)
    public static let url = Self(rawValue: 1 << 6)
    public static let status = Self(rawValue: 1 << 7)
    public static let contentRating = Self(rawValue: 1 << 8)
    public static let viewer = Self(rawValue: 1 << 9)
    public static let neverUpdate = Self(rawValue: 1 << 10)
}

// MARK: - Viewer raw storage (Core Data Int16 wire values)

/// Stored as Int16 in SQLite / backups (matches Core Data `viewer`).
public enum ViewerRaw: Int, Codable, Sendable, Hashable {
    case unknown = 0
    case rightToLeft = 1
    case leftToRight = 2
    case vertical = 3
    case webtoon = 4

    public init(domain: ReadingMode?) {
        guard let domain else {
            self = .unknown
            return
        }
        switch domain {
        case .unknown: self = .unknown
        case .rtl: self = .rightToLeft
        case .ltr: self = .leftToRight
        case .vertical: self = .vertical
        case .webtoon, .continuous: self = .webtoon
        }
    }

    public var domain: ReadingMode? {
        switch self {
        case .unknown: nil
        case .rightToLeft: .rtl
        case .leftToRight: .ltr
        case .vertical: .vertical
        case .webtoon: .webtoon
        }
    }
}

// MARK: - Full manga row (Domain DTO + persistence-only fields)

/// Complete manga row as stored / used by repositories.
public struct MangaRecordDTO: Hashable, Codable, Sendable, Identifiable {
    public var id: MangaID
    public var title: String
    public var author: String?
    public var artist: String?
    public var description: String?
    public var tags: [String]
    public var coverURL: String?
    public var url: String?
    public var status: PublishingStatus
    public var contentRating: ContentRating
    /// Raw viewer integer (Core Data wire value). Prefer `viewer` for domain mapping.
    public var viewerRaw: Int
    public var neverUpdate: Bool
    public var nextUpdateTime: Date?
    public var chapterFlags: Int
    public var langFilter: String?
    public var scanlatorFilter: [String]
    public var editedKeys: EditedKeys

    public var viewer: ReadingMode? {
        ViewerRaw(rawValue: viewerRaw)?.domain
    }

    public init(
        id: MangaID,
        title: String,
        author: String? = nil,
        artist: String? = nil,
        description: String? = nil,
        tags: [String] = [],
        coverURL: String? = nil,
        url: String? = nil,
        status: PublishingStatus = .unknown,
        contentRating: ContentRating = .safe,
        viewerRaw: Int = 0,
        neverUpdate: Bool = false,
        nextUpdateTime: Date? = nil,
        chapterFlags: Int = 0,
        langFilter: String? = nil,
        scanlatorFilter: [String] = [],
        editedKeys: EditedKeys = []
    ) {
        self.id = id
        self.title = title
        self.author = author
        self.artist = artist
        self.description = description
        self.tags = tags
        self.coverURL = coverURL
        self.url = url
        self.status = status
        self.contentRating = contentRating
        self.viewerRaw = viewerRaw
        self.neverUpdate = neverUpdate
        self.nextUpdateTime = nextUpdateTime
        self.chapterFlags = chapterFlags
        self.langFilter = langFilter
        self.scanlatorFilter = scanlatorFilter
        self.editedKeys = editedKeys
    }

    public func toDomain() -> MangaDTO {
        MangaDTO(
            id: id,
            title: title,
            author: author,
            artist: artist,
            description: description,
            tags: tags,
            coverURL: coverURL,
            url: url,
            status: status,
            contentRating: contentRating,
            viewer: viewer ?? .unknown
        )
    }
}

// MARK: - Chapter filters (CoreDataManager.ChapterFilters)

public struct ChapterFilters: Hashable, Codable, Sendable {
    public var flags: Int
    public var language: String?
    public var scanlators: [String]?

    public init(flags: Int = 0, language: String? = nil, scanlators: [String]? = nil) {
        self.flags = flags
        self.language = language
        self.scanlators = scanlators
    }
}

// MARK: - History

public struct HistoryDTO: Hashable, Codable, Sendable, Identifiable {
    public var id: ChapterID
    public var dateRead: Date
    public var progress: Int
    public var total: Int
    public var completed: Bool
    public var scrollPosition: Double?

    public init(
        id: ChapterID,
        dateRead: Date = .distantPast,
        progress: Int = -1,
        total: Int = 0,
        completed: Bool = false,
        scrollPosition: Double? = nil
    ) {
        self.id = id
        self.dateRead = dateRead
        self.progress = progress
        self.total = total
        self.completed = completed
        self.scrollPosition = scrollPosition
    }
}

// MARK: - Library row (without unread join)

public struct LibraryMangaDTO: Hashable, Codable, Sendable, Identifiable {
    public var id: MangaID
    public var dateAdded: Date
    public var lastOpened: Date
    public var lastRead: Date?
    public var lastUpdated: Date
    public var lastUpdatedChapters: Date
    public var lastChapter: Date?
    public var categoryTitles: [String]

    public init(
        id: MangaID,
        dateAdded: Date = .now,
        lastOpened: Date = .now,
        lastRead: Date? = nil,
        lastUpdated: Date = .now,
        lastUpdatedChapters: Date = .now,
        lastChapter: Date? = nil,
        categoryTitles: [String] = []
    ) {
        self.id = id
        self.dateAdded = dateAdded
        self.lastOpened = lastOpened
        self.lastRead = lastRead
        self.lastUpdated = lastUpdated
        self.lastUpdatedChapters = lastUpdatedChapters
        self.lastChapter = lastChapter
        self.categoryTitles = categoryTitles
    }
}

// MARK: - Category

public struct CategoryDTO: Hashable, Codable, Sendable, Identifiable {
    public var id: Int64
    public var title: String
    public var sort: Int
    public var isGroup: Bool
    /// Opaque filter-group payload (JSON `[LibraryFilter]` when present).
    public var data: Data?

    public init(
        id: Int64 = 0,
        title: String,
        sort: Int = 0,
        isGroup: Bool = false,
        data: Data? = nil
    ) {
        self.id = id
        self.title = title
        self.sort = sort
        self.isGroup = isGroup
        self.data = data
    }
}

/// Minimal filter-group view used by category repository (parity with Shared FilterGroup).
public struct FilterGroupDTO: Hashable, Codable, Sendable {
    public var title: String
    public var filtersJSON: Data

    public init(title: String, filtersJSON: Data) {
        self.title = title
        self.filtersJSON = filtersJSON
    }
}

// MARK: - Track

public struct TrackDTO: Hashable, Codable, Sendable, Identifiable {
    /// Remote media id on the tracker service.
    public var remoteId: String
    public var trackerId: String
    public var mangaId: MangaID
    public var title: String?
    public var chapterOffset: Int

    public var id: String { "\(trackerId).\(mangaId.description).\(remoteId)" }

    public init(
        remoteId: String,
        trackerId: String,
        mangaId: MangaID,
        title: String? = nil,
        chapterOffset: Int = 0
    ) {
        self.remoteId = remoteId
        self.trackerId = trackerId
        self.mangaId = mangaId
        self.title = title
        self.chapterOffset = chapterOffset
    }
}

// MARK: - Source

public struct SourceDTO: Hashable, Codable, Sendable, Identifiable {
    public var id: SourceID
    public var apiVersion: String
    public var path: String?
    public var listing: Int
    /// Serialized custom source config (e.g. Komga/Kavita), when present.
    public var customSource: Data?

    public init(
        id: SourceID,
        apiVersion: String = "0.6",
        path: String? = nil,
        listing: Int = 0,
        customSource: Data? = nil
    ) {
        self.id = id
        self.apiVersion = apiVersion
        self.path = path
        self.listing = listing
        self.customSource = customSource
    }
}

// MARK: - Manga update

public struct MangaUpdateDTO: Hashable, Codable, Sendable, Identifiable {
    public var id: ChapterID
    public var date: Date
    public var viewed: Bool

    public init(id: ChapterID, date: Date = .now, viewed: Bool = false) {
        self.id = id
        self.date = date
        self.viewed = viewed
    }
}

// MARK: - Reading session

public struct ReadingSessionDTO: Hashable, Codable, Sendable, Identifiable {
    public var id: Int64
    public var chapterId: ChapterID
    public var startDate: Date
    public var endDate: Date
    public var pagesRead: Int

    public init(
        id: Int64 = 0,
        chapterId: ChapterID,
        startDate: Date,
        endDate: Date,
        pagesRead: Int
    ) {
        self.id = id
        self.chapterId = chapterId
        self.startDate = startDate
        self.endDate = endDate
        self.pagesRead = pagesRead
    }
}

// MARK: - Local file info

public struct LocalFileInfoDTO: Hashable, Codable, Sendable, Identifiable {
    public var id: Int64
    public var path: String
    public var dateCreated: Date?
    public var dateModified: Date?
    public var mangaId: MangaID?
    public var chapterId: ChapterID?

    public init(
        id: Int64 = 0,
        path: String,
        dateCreated: Date? = nil,
        dateModified: Date? = nil,
        mangaId: MangaID? = nil,
        chapterId: ChapterID? = nil
    ) {
        self.id = id
        self.path = path
        self.dateCreated = dateCreated
        self.dateModified = dateModified
        self.mangaId = mangaId
        self.chapterId = chapterId
    }
}

// MARK: - Insights (parity with Shared/Models/Insights)

public struct HeatmapData: Hashable, Codable, Sendable {
    public let startDate: Date
    public let values: [Int]

    public init(startDate: Date, values: [Int]) {
        self.startDate = startDate
        self.values = values
    }

    public static func daysAndStartDate(now: Date = .now, calendar: Calendar = .current) -> (totalDays: Int, startDate: Date) {
        let today = calendar.startOfDay(for: now)
        let initialStartDate = calendar.date(byAdding: .day, value: -364, to: today)!
        let weekday = calendar.component(.weekday, from: initialStartDate)
        let firstWeekday = calendar.firstWeekday
        let daysToSubtract = (weekday - firstWeekday + 7) % 7
        let alignedStartDate = calendar.date(byAdding: .day, value: -daysToSubtract, to: initialStartDate)!
        let totalDays = 365 + daysToSubtract
        return (totalDays, alignedStartDate)
    }

    public static func empty(now: Date = .now, calendar: Calendar = .current) -> HeatmapData {
        let (totalDays, startDate) = daysAndStartDate(now: now, calendar: calendar)
        return .init(startDate: startDate, values: Array(repeating: 0, count: totalDays))
    }
}

public struct MonthData: Hashable, Codable, Sendable {
    public var january: Int = 0
    public var february: Int = 0
    public var march: Int = 0
    public var april: Int = 0
    public var may: Int = 0
    public var june: Int = 0
    public var july: Int = 0
    public var august: Int = 0
    public var september: Int = 0
    public var october: Int = 0
    public var november: Int = 0
    public var december: Int = 0

    public init(
        january: Int = 0, february: Int = 0, march: Int = 0, april: Int = 0,
        may: Int = 0, june: Int = 0, july: Int = 0, august: Int = 0,
        september: Int = 0, october: Int = 0, november: Int = 0, december: Int = 0
    ) {
        self.january = january; self.february = february; self.march = march; self.april = april
        self.may = may; self.june = june; self.july = july; self.august = august
        self.september = september; self.october = october; self.november = november; self.december = december
    }

    public subscript(month: Int) -> Int {
        get {
            switch month {
            case 1: january; case 2: february; case 3: march; case 4: april
            case 5: may; case 6: june; case 7: july; case 8: august
            case 9: september; case 10: october; case 11: november; case 12: december
            default: 0
            }
        }
        set {
            switch month {
            case 1: january = newValue; case 2: february = newValue; case 3: march = newValue; case 4: april = newValue
            case 5: may = newValue; case 6: june = newValue; case 7: july = newValue; case 8: august = newValue
            case 9: september = newValue; case 10: october = newValue; case 11: november = newValue; case 12: december = newValue
            default: break
            }
        }
    }
}

public struct YearlyMonthData: Hashable, Codable, Sendable {
    public let year: Int
    public let data: MonthData

    public init(year: Int, data: MonthData) {
        self.year = year
        self.data = data
    }
}

public struct BasicStats: Hashable, Codable, Sendable {
    public var pagesTotal: Int = 0
    public var pagesMonth: Int = 0
    public var pagesYear: Int = 0
    public var seriesTotal: Int = 0
    public var seriesMonth: Int = 0
    public var seriesYear: Int = 0
    public var hoursTotal: Int = 0
    public var hoursMonth: Int = 0
    public var hoursYear: Int = 0

    public init(
        pagesTotal: Int = 0, pagesMonth: Int = 0, pagesYear: Int = 0,
        seriesTotal: Int = 0, seriesMonth: Int = 0, seriesYear: Int = 0,
        hoursTotal: Int = 0, hoursMonth: Int = 0, hoursYear: Int = 0
    ) {
        self.pagesTotal = pagesTotal
        self.pagesMonth = pagesMonth
        self.pagesYear = pagesYear
        self.seriesTotal = seriesTotal
        self.seriesMonth = seriesMonth
        self.seriesYear = seriesYear
        self.hoursTotal = hoursTotal
        self.hoursMonth = hoursMonth
        self.hoursYear = hoursYear
    }
}

public struct InsightsData: Hashable, Codable, Sendable {
    public var currentStreak: Int
    public var longestStreak: Int
    public var heatmapData: HeatmapData
    public var chartData: [YearlyMonthData]
    public var basicStats: BasicStats

    public init(
        currentStreak: Int = 0,
        longestStreak: Int = 0,
        heatmapData: HeatmapData = .empty(),
        chartData: [YearlyMonthData] = [],
        basicStats: BasicStats = .init()
    ) {
        self.currentStreak = currentStreak
        self.longestStreak = longestStreak
        self.heatmapData = heatmapData
        self.chartData = chartData
        self.basicStats = basicStats
    }
}

// MARK: - Reading history map (CoreDataManager.getReadingHistory)

/// page: -1 if completed, else progress; date: unix seconds or -1
public typealias ReadingHistoryMap = [String: (page: Int, date: Int)]
