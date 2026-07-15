//
//  LibraryFilter.swift
//  AidokuDomain
//

/// Library-level filter method.
public enum LibraryFilterMethod: Int, Codable, Sendable, CaseIterable, Hashable {
    case downloaded = 0
    case tracking
    case hasUnread
    case started
    case completed
    case source
    case contentRating
    case category
}

/// A library filter option (include/exclude + optional value).
public struct LibraryFilter: Hashable, Codable, Sendable {
    public var type: LibraryFilterMethod
    public var value: String?
    public var exclude: Bool

    public init(type: LibraryFilterMethod, value: String? = nil, exclude: Bool = false) {
        self.type = type
        self.value = value
        self.exclude = exclude
    }
}

/// Named group of library filters (category filter group).
public struct FilterGroup: Hashable, Codable, Sendable, Identifiable {
    public var id: String { title }
    public var title: String
    public var filters: [LibraryFilter]

    public init(title: String, filters: [LibraryFilter] = []) {
        self.title = title
        self.filters = filters
    }

    public static func == (lhs: FilterGroup, rhs: FilterGroup) -> Bool {
        lhs.title == rhs.title
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(title)
    }
}

/// Pure library filtering helpers.
public enum LibraryFilterEngine: Sendable {
    public struct Context: Sendable {
        public var downloadedMangaKeys: Set<String>
        public var trackedMangaKeys: Set<String>
        /// Manga keys the user has started reading.
        public var startedMangaKeys: Set<String>

        public init(
            downloadedMangaKeys: Set<String> = [],
            trackedMangaKeys: Set<String> = [],
            startedMangaKeys: Set<String> = []
        ) {
            self.downloadedMangaKeys = downloadedMangaKeys
            self.trackedMangaKeys = trackedMangaKeys
            self.startedMangaKeys = startedMangaKeys
        }
    }

    public static func filter(
        _ entries: [LibraryEntry],
        filters: [LibraryFilter],
        context: Context
    ) -> [LibraryEntry] {
        guard !filters.isEmpty else { return entries }
        return entries.filter { entry in
            filters.allSatisfy { matches(entry: entry, filter: $0, context: context) }
        }
    }

    private static func matches(
        entry: LibraryEntry,
        filter: LibraryFilter,
        context: Context
    ) -> Bool {
        let positive: Bool
        switch filter.type {
        case .downloaded:
            positive = context.downloadedMangaKeys.contains(entry.manga.mangaKey)
                || entry.downloadCount > 0
        case .tracking:
            positive = context.trackedMangaKeys.contains(entry.manga.mangaKey)
        case .hasUnread:
            positive = entry.unreadCount > 0
        case .started:
            positive = context.startedMangaKeys.contains(entry.manga.mangaKey)
                || entry.lastRead != nil
        case .completed:
            positive = entry.manga.status == .completed
        case .source:
            if let value = filter.value {
                positive = entry.manga.sourceKey == value
            } else {
                positive = true
            }
        case .contentRating:
            if let value = filter.value, let rating = ContentRating(stringValue: value) {
                positive = entry.manga.contentRating == rating
            } else if let value = filter.value, let raw = Int(value),
                      let rating = ContentRating(rawValue: raw) {
                positive = entry.manga.contentRating == rating
            } else {
                positive = true
            }
        case .category:
            if let value = filter.value {
                positive = entry.categoryTitles.contains(value)
            } else {
                positive = true
            }
        }
        return filter.exclude ? !positive : positive
    }
}
