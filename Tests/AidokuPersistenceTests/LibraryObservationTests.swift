//
//  LibraryObservationTests.swift
//  AidokuPersistenceTests
//

import AidokuDomain
import AidokuPersistence
import GRDB
import XCTest

final class LibraryObservationTests: XCTestCase {
    func testLibraryEntriesObservationSnapshot() throws {
        let db = try AppDatabase.empty()
        let mangaId = MangaID(sourceKey: "s", mangaKey: "m")
        try db.library.addToLibrary(manga: MangaRecordDTO(id: mangaId, title: "Observed"))

        // Ensure observation type is constructible
        _ = LibraryObservation.libraryEntries()
        _ = db.libraryEntriesObservation()

        let snapshot = try db.libraryEntries()
        XCTAssertEqual(snapshot.count, 1)
        XCTAssertEqual(snapshot[0].manga.title, "Observed")
        XCTAssertEqual(snapshot[0].unreadCount, 0)
    }

    func testCategoryObservationTitles() throws {
        let db = try AppDatabase.empty()
        _ = try db.category.create(title: "A")
        _ = try db.category.create(title: "B")
        _ = try db.category.create(title: "Group", group: true)

        _ = LibraryObservation.categoryTitles()
        let repoTitles = try db.category.getTitles(excludeFilterGroups: true)
        XCTAssertEqual(Set(repoTitles), Set(["A", "B"]))
    }

    func testUnreadCountInEntries() throws {
        let db = try AppDatabase.empty()
        let mangaId = MangaID(sourceKey: "s", mangaKey: "m")
        try db.library.addToLibrary(
            manga: MangaRecordDTO(id: mangaId, title: "T"),
            chapters: [
                ChapterDTO(id: ChapterID(sourceKey: "s", mangaKey: "m", chapterKey: "c1"), sourceOrder: 0),
                ChapterDTO(id: ChapterID(sourceKey: "s", mangaKey: "m", chapterKey: "c2"), sourceOrder: 1),
            ]
        )
        _ = try db.history.setCompleted(sourceId: "s", mangaId: "m", chapterIds: ["c1"])

        let entries = try db.libraryEntries()
        XCTAssertEqual(entries[0].unreadCount, 1)
    }

    func testObservationTracksAfterMutation() throws {
        let db = try AppDatabase.empty()
        let exp = expectation(description: "observation")
        exp.expectedFulfillmentCount = 2 // initial + after insert

        var received: [[LibraryEntry]] = []
        let observation = LibraryObservation.libraryEntries()
        let cancellable = observation.start(
            in: db.reader,
            scheduling: .immediate,
            onError: { error in
                XCTFail("observation error: \(error)")
            },
            onChange: { entries in
                received.append(entries)
                exp.fulfill()
            }
        )

        let mangaId = MangaID(sourceKey: "s", mangaKey: "m")
        try db.library.addToLibrary(manga: MangaRecordDTO(id: mangaId, title: "Live"))

        wait(for: [exp], timeout: 2.0)
        XCTAssertEqual(received.last?.count, 1)
        XCTAssertEqual(received.last?.first?.manga.title, "Live")
        _ = cancellable
    }
}
