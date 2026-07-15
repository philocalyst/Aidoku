//
//  LibrarySort.swift
//  AidokuDomain
//

/// Library pin mode.
public enum LibraryPinType: String, Codable, Sendable, CaseIterable, Hashable {
    case none
    case unread
    case updatedChapters
}

/// Library sort method (matches Shared `LibraryViewModel.SortMethod` raw values).
public enum LibrarySortOption: Int, Codable, Sendable, CaseIterable, Hashable {
    case alphabetical = 0
    case lastRead = 1
    case lastOpened = 2
    case lastUpdated = 3
    case dateAdded = 4
    case lastChapter = 5
    case unreadChapters = 6
    case totalChapters = 7
}

/// Pure library sorting and pinning.
public enum LibrarySort: Sendable {
    public static func sort(
        _ entries: [LibraryEntry],
        by option: LibrarySortOption,
        ascending: Bool
    ) -> [LibraryEntry] {
        switch option {
        case .alphabetical:
            // Default alphabetical is A→Z when ascending == false (UI inverts labels).
            return entries.sorted {
                let cmp = $0.title.localizedCaseInsensitiveCompare($1.title)
                return ascending ? cmp == .orderedDescending : cmp == .orderedAscending
            }
        case .lastRead:
            return entries.sorted {
                let lhs = $0.lastRead ?? .distantPast
                let rhs = $1.lastRead ?? .distantPast
                return ascending ? lhs < rhs : lhs > rhs
            }
        case .lastOpened:
            return entries.sorted {
                ascending ? $0.lastOpened < $1.lastOpened : $0.lastOpened > $1.lastOpened
            }
        case .lastUpdated:
            return entries.sorted {
                ascending ? $0.lastUpdated < $1.lastUpdated : $0.lastUpdated > $1.lastUpdated
            }
        case .dateAdded:
            return entries.sorted {
                ascending ? $0.dateAdded < $1.dateAdded : $0.dateAdded > $1.dateAdded
            }
        case .lastChapter:
            return entries.sorted {
                let lhs = $0.lastChapter ?? .distantPast
                let rhs = $1.lastChapter ?? .distantPast
                return ascending ? lhs < rhs : lhs > rhs
            }
        case .unreadChapters:
            return entries.sorted {
                ascending ? $0.unreadCount < $1.unreadCount : $0.unreadCount > $1.unreadCount
            }
        case .totalChapters:
            return entries.sorted {
                ascending ? $0.chapterCount < $1.chapterCount : $0.chapterCount > $1.chapterCount
            }
        }
    }

    /// Split into pinned + unpinned according to pin type, each sorted.
    public static func partition(
        _ entries: [LibraryEntry],
        pin: LibraryPinType,
        sort option: LibrarySortOption,
        ascending: Bool
    ) -> (pinned: [LibraryEntry], unpinned: [LibraryEntry]) {
        guard pin != .none else {
            return ([], sort(entries, by: option, ascending: ascending))
        }
        var pinned: [LibraryEntry] = []
        var unpinned: [LibraryEntry] = []
        for entry in entries {
            switch pin {
            case .none:
                unpinned.append(entry)
            case .unread:
                if entry.unreadCount > 0 { pinned.append(entry) } else { unpinned.append(entry) }
            case .updatedChapters:
                // Treat lastUpdatedChapters newer than lastOpened as "updated".
                if let updated = entry.lastUpdatedChapters, updated > entry.lastOpened {
                    pinned.append(entry)
                } else {
                    unpinned.append(entry)
                }
            }
        }
        return (
            sort(pinned, by: option, ascending: ascending),
            sort(unpinned, by: option, ascending: ascending)
        )
    }
}
