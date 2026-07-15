//
//  ChapterSort.swift
//  AidokuDomain
//

/// Chapter list sort method (packed into `chapterFlags` bits 1…3).
public enum ChapterSortOption: Int, Codable, Sendable, CaseIterable, Hashable {
    case sourceOrder = 0
    case chapter = 1
    case uploadDate = 2

    public init(flags: Int) {
        let option = (flags & ChapterFlagMask.sortMethod) >> 1
        self = ChapterSortOption(rawValue: option) ?? .sourceOrder
    }
}

/// Pure chapter sorting.
public enum ChapterSort: Sendable {
    public static func sort(
        _ chapters: [ChapterDTO],
        by option: ChapterSortOption,
        ascending: Bool
    ) -> [ChapterDTO] {
        switch option {
        case .sourceOrder:
            // Source order is the natural array order from the source;
            // ascending reverses the default (newest-first) presentation.
            return ascending ? chapters.reversed() : chapters
        case .chapter:
            return chapters.sorted {
                let lhs = $0.chapterNumber ?? -1
                let rhs = $1.chapterNumber ?? -1
                return ascending ? lhs < rhs : lhs > rhs
            }
        case .uploadDate:
            return chapters.sorted {
                let lhs = $0.dateUploaded ?? .distantPast
                let rhs = $1.dateUploaded ?? .distantPast
                return ascending ? lhs < rhs : lhs > rhs
            }
        }
    }

    /// Sort then filter in one pass.
    public static func process(
        _ chapters: [ChapterDTO],
        sort option: ChapterSortOption,
        ascending: Bool,
        filters: [ChapterFilterOption],
        context: ChapterFilter.Context
    ) -> [ChapterDTO] {
        let sorted = sort(chapters, by: option, ascending: ascending)
        return ChapterFilter.filter(sorted, options: filters, context: context)
    }
}
