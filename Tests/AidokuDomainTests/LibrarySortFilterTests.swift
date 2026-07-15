//
//  LibrarySortFilterTests.swift
//  AidokuDomainTests
//

import AidokuDomain
import XCTest

final class LibrarySortFilterTests: XCTestCase {
    private func entry(
        title: String,
        key: String = UUID().uuidString,
        unread: Int = 0,
        chapters: Int = 0,
        dateAdded: Date = .now,
        lastOpened: Date = .now,
        lastRead: Date? = nil,
        categories: [String] = [],
        status: PublishingStatus = .ongoing,
        downloads: Int = 0
    ) -> LibraryEntry {
        LibraryEntry(
            manga: MangaDTO(
                id: MangaID(sourceKey: "s", mangaKey: key),
                title: title,
                status: status
            ),
            dateAdded: dateAdded,
            lastOpened: lastOpened,
            lastRead: lastRead,
            unreadCount: unread,
            chapterCount: chapters,
            downloadCount: downloads,
            categoryTitles: categories
        )
    }

    func testSortAlphabetical() {
        let entries = [entry(title: "Zeta"), entry(title: "Alpha"), entry(title: "Beta")]
        let sorted = LibrarySort.sort(entries, by: .alphabetical, ascending: false)
        XCTAssertEqual(sorted.map(\.title), ["Alpha", "Beta", "Zeta"])
    }

    func testSortUnread() {
        let entries = [
            entry(title: "a", unread: 1),
            entry(title: "b", unread: 5),
            entry(title: "c", unread: 0),
        ]
        let sorted = LibrarySort.sort(entries, by: .unreadChapters, ascending: false)
        XCTAssertEqual(sorted.map(\.title), ["b", "a", "c"])
    }

    func testSortDateAdded() {
        let d1 = Date(timeIntervalSince1970: 100)
        let d2 = Date(timeIntervalSince1970: 200)
        let entries = [
            entry(title: "old", dateAdded: d1),
            entry(title: "new", dateAdded: d2),
        ]
        let sorted = LibrarySort.sort(entries, by: .dateAdded, ascending: false)
        XCTAssertEqual(sorted.map(\.title), ["new", "old"])
    }

    func testPartitionPinnedUnread() {
        let entries = [
            entry(title: "a", unread: 2),
            entry(title: "b", unread: 0),
            entry(title: "c", unread: 1),
        ]
        let (pinned, unpinned) = LibrarySort.partition(
            entries,
            pin: .unread,
            sort: .alphabetical,
            ascending: false
        )
        XCTAssertEqual(Set(pinned.map(\.title)), ["a", "c"])
        XCTAssertEqual(unpinned.map(\.title), ["b"])
    }

    func testLibraryFilterHasUnreadAndCategory() {
        let entries = [
            entry(title: "a", unread: 1, categories: ["Favorites"]),
            entry(title: "b", unread: 0, categories: ["Archive"]),
            entry(title: "c", unread: 3, categories: ["Favorites"]),
        ]
        let filtered = LibraryFilterEngine.filter(
            entries,
            filters: [
                LibraryFilter(type: .hasUnread),
                LibraryFilter(type: .category, value: "Favorites"),
            ],
            context: .init()
        )
        XCTAssertEqual(Set(filtered.map(\.title)), ["a", "c"])
    }

    func testLibraryFilterExcludeCompleted() {
        let entries = [
            entry(title: "a", status: .completed),
            entry(title: "b", status: .ongoing),
        ]
        let filtered = LibraryFilterEngine.filter(
            entries,
            filters: [LibraryFilter(type: .completed, exclude: true)],
            context: .init()
        )
        XCTAssertEqual(filtered.map(\.title), ["b"])
    }

    func testLibraryFilterContentRating() {
        let safe = LibraryEntry(
            manga: MangaDTO(
                id: MangaID(sourceKey: "s", mangaKey: "1"),
                title: "safe",
                contentRating: .safe
            )
        )
        let nsfw = LibraryEntry(
            manga: MangaDTO(
                id: MangaID(sourceKey: "s", mangaKey: "2"),
                title: "nsfw",
                contentRating: .nsfw
            )
        )
        let filtered = LibraryFilterEngine.filter(
            [safe, nsfw],
            filters: [LibraryFilter(type: .contentRating, value: "nsfw")],
            context: .init()
        )
        XCTAssertEqual(filtered.map(\.title), ["nsfw"])
    }
}
