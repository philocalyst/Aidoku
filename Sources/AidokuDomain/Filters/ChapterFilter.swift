//
//  ChapterFilter.swift
//  AidokuDomain
//

/// Chapter list filter method.
public enum ChapterFilterMethod: String, Codable, Sendable, CaseIterable, Hashable {
    case downloaded
    case unread
    case locked
}

/// A chapter list filter option with optional exclusion.
public struct ChapterFilterOption: Hashable, Codable, Sendable {
    public var type: ChapterFilterMethod
    public var exclude: Bool

    public init(type: ChapterFilterMethod, exclude: Bool = false) {
        self.type = type
        self.exclude = exclude
    }

    /// Parse download/unread/locked filters from packed flags.
    public static func parseOptions(flags: Int) -> [ChapterFilterOption] {
        var result: [ChapterFilterOption] = []
        if flags & ChapterFlagMask.downloadFilterEnabled != 0 {
            result.append(.init(
                type: .downloaded,
                exclude: flags & ChapterFlagMask.downloadFilterExcluded != 0
            ))
        }
        if flags & ChapterFlagMask.unreadFilterEnabled != 0 {
            result.append(.init(
                type: .unread,
                exclude: flags & ChapterFlagMask.unreadFilterExcluded != 0
            ))
        }
        if flags & ChapterFlagMask.lockedFilterEnabled != 0 {
            result.append(.init(
                type: .locked,
                exclude: flags & ChapterFlagMask.lockedFilterExcluded != 0
            ))
        }
        return result
    }
}

/// Pure chapter filtering (caller supplies download/read predicates).
public enum ChapterFilter: Sendable {
    public struct Context: Sendable {
        /// Chapter keys that are fully downloaded.
        public var downloadedKeys: Set<String>
        /// Chapter keys that are completed (read).
        public var completedKeys: Set<String>
        public var language: String?
        public var scanlators: [String]

        public init(
            downloadedKeys: Set<String> = [],
            completedKeys: Set<String> = [],
            language: String? = nil,
            scanlators: [String] = []
        ) {
            self.downloadedKeys = downloadedKeys
            self.completedKeys = completedKeys
            self.language = language
            self.scanlators = scanlators
        }
    }

    public static func filter(
        _ chapters: [ChapterDTO],
        options: [ChapterFilterOption],
        context: Context
    ) -> [ChapterDTO] {
        var result = chapters

        if context.language != nil || !context.scanlators.isEmpty {
            result = result.filter { chapter in
                let langOK: Bool = {
                    if let language = context.language {
                        return chapter.language == language
                    }
                    return true
                }()
                let scanOK: Bool = {
                    if context.scanlators.isEmpty { return true }
                    if chapter.scanlators.isEmpty {
                        return context.scanlators.contains("")
                    }
                    return context.scanlators.contains(where: chapter.scanlators.contains)
                }()
                return langOK && scanOK
            }
        }

        for option in options {
            switch option.type {
            case .downloaded:
                result = result.filter {
                    let isDownloaded = context.downloadedKeys.contains($0.chapterKey)
                    return option.exclude ? !isDownloaded : isDownloaded
                }
            case .unread:
                result = result.filter {
                    let isCompleted = context.completedKeys.contains($0.chapterKey)
                    return option.exclude ? isCompleted : !isCompleted
                }
            case .locked:
                result = result.filter {
                    option.exclude ? !$0.locked : $0.locked
                }
            }
        }

        return result
    }

    /// Pack sort + filter options into the chapterFlags integer.
    public static func packFlags(
        sort: ChapterSortOption,
        ascending: Bool,
        filters: [ChapterFilterOption]
    ) -> Int {
        var flags = 0
        if ascending {
            flags |= ChapterFlagMask.sortAscending
        }
        flags |= sort.rawValue << 1
        for filter in filters {
            switch filter.type {
            case .downloaded:
                flags |= ChapterFlagMask.downloadFilterEnabled
                if filter.exclude { flags |= ChapterFlagMask.downloadFilterExcluded }
            case .unread:
                flags |= ChapterFlagMask.unreadFilterEnabled
                if filter.exclude { flags |= ChapterFlagMask.unreadFilterExcluded }
            case .locked:
                flags |= ChapterFlagMask.lockedFilterEnabled
                if filter.exclude { flags |= ChapterFlagMask.lockedFilterExcluded }
            }
        }
        return flags
    }

    /// Unpack sort option + ascending from flags.
    public static func unpackSort(flags: Int) -> (option: ChapterSortOption, ascending: Bool) {
        let option = ChapterSortOption(flags: flags)
        let ascending = flags & ChapterFlagMask.sortAscending != 0
        return (option, ascending)
    }
}
