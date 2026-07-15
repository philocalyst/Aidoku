//
//  BackupCodableTests.swift
//  AidokuDomainTests
//

import AidokuDomain
import XCTest

final class BackupCodableTests: XCTestCase {
    func testBackupRoundTrip() throws {
        let manga = BackupManga(
            id: "m1",
            sourceId: "local",
            title: "Test",
            status: 1,
            nsfw: 0,
            viewer: 1
        )
        let chapter = BackupChapter(
            sourceId: "local",
            mangaId: "m1",
            id: "c1",
            lang: "en",
            chapter: 1,
            sourceOrder: 0
        )
        let library = BackupLibraryManga(
            lastOpened: Date(timeIntervalSince1970: 100),
            lastUpdated: Date(timeIntervalSince1970: 100),
            dateAdded: Date(timeIntervalSince1970: 50),
            categories: ["Fav"],
            mangaId: "m1",
            sourceId: "local"
        )
        let history = BackupHistory(
            dateRead: Date(timeIntervalSince1970: 90),
            sourceId: "local",
            chapterId: "c1",
            mangaId: "m1",
            progress: 3,
            total: 10,
            completed: false
        )
        let track = BackupTrackItem(
            id: "t1",
            trackerId: "anilist",
            mangaId: "m1",
            sourceId: "local",
            chapterOffset: 2
        )
        let session = BackupReadingSession(
            pagesRead: 5,
            startDate: Date(timeIntervalSince1970: 80),
            endDate: Date(timeIntervalSince1970: 90),
            sourceId: "local",
            mangaId: "m1",
            chapterId: "c1"
        )
        let update = BackupUpdate(
            date: Date(timeIntervalSince1970: 95),
            viewed: false,
            sourceId: "local",
            mangaId: "m1",
            chapterId: "c1"
        )
        let backup = Backup(
            library: [library],
            history: [history],
            manga: [manga],
            chapters: [chapter],
            trackItems: [track],
            readingSessions: [session],
            updates: [update],
            categories: [.init(title: "Fav"), .init(title: "Group", sort: 1, group: true)],
            sources: [.init(id: "local"), .init(id: "komga", apiVersion: "0.7", config: Data([1, 0]))],
            sourceLists: ["https://example.com/list.json"],
            settings: ["Library.sortOption": .int(2)],
            date: Date(timeIntervalSince1970: 200),
            name: "Test Backup",
            version: "1.0"
        )

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        let data = try encoder.encode(backup)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        let decoded = try decoder.decode(Backup.self, from: data)

        XCTAssertEqual(decoded.name, "Test Backup")
        XCTAssertEqual(decoded.manga?.first?.title, "Test")
        XCTAssertEqual(decoded.chapters?.first?.chapter, 1)
        XCTAssertEqual(decoded.library?.first?.categories, ["Fav"])
        XCTAssertEqual(decoded.trackItems?.first?.chapterOffset, 2)
        XCTAssertEqual(decoded.categories?.count, 2)
        XCTAssertEqual(decoded.categories?.first?.title, "Fav")
        XCTAssertEqual(decoded.sources?.first?.id, "local")
        XCTAssertEqual(decoded.settings?["Library.sortOption"]?.intValue, 2)
    }

    func testBackupCategoryStringDecode() throws {
        let data = try JSONEncoder().encode(["Favorites", "Reading"])
        let decoded = try JSONDecoder().decode([BackupCategory].self, from: data)
        XCTAssertEqual(decoded.map(\.title), ["Favorites", "Reading"])
    }

    func testBackupSourceStringDecode() throws {
        let data = try JSONEncoder().encode(["local", "komga"])
        let decoded = try JSONDecoder().decode([BackupSource].self, from: data)
        XCTAssertEqual(decoded.map(\.id), ["local", "komga"])
    }

    func testMangaDTOConversion() {
        let dto = MangaDTO(
            id: MangaID(sourceKey: "s", mangaKey: "m"),
            title: "T",
            contentRating: .suggestive,
            viewer: .rtl
        )
        let backup = BackupManga(from: dto)
        let roundTrip = backup.toMangaDTO()
        XCTAssertEqual(roundTrip.title, "T")
        XCTAssertEqual(roundTrip.contentRating, .suggestive)
        XCTAssertEqual(roundTrip.viewer, .rtl)
    }

    func testChapterDTOConversion() {
        let dto = ChapterDTO(
            id: ChapterID(sourceKey: "s", mangaKey: "m", chapterKey: "c"),
            title: "Ch",
            chapterNumber: 3,
            scanlator: "G1, G2"
        )
        let backup = BackupChapter(from: dto)
        let roundTrip = backup.toChapterDTO()
        XCTAssertEqual(roundTrip.title, "Ch")
        XCTAssertEqual(roundTrip.chapterNumber, 3)
        XCTAssertEqual(roundTrip.scanlators, ["G1", "G2"])
    }
}
