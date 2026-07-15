//
//  BackupTests.swift
//  AidokuPersistenceTests
//

import AidokuDomain
import AidokuPersistence
import XCTest

final class BackupTests: XCTestCase {
    private var db: AppDatabase!

    override func setUpWithError() throws {
        db = try AppDatabase.empty()
    }

    func testBinaryPlistRoundTrip() throws {
        try seedSampleData()

        let exporter = BackupExporter(database: db)
        let backup = try exporter.export(options: .init(
            libraryEntries: true,
            history: true,
            chapters: true,
            tracking: true,
            readingSessions: true,
            updates: true,
            categories: true,
            name: "Test",
            version: "0.8.3"
        ))

        let data = try backup.encodeBinaryPlist()
        let decoded = Backup.decode(from: data)
        XCTAssertNotNil(decoded)
        XCTAssertEqual(decoded?.name, "Test")
        XCTAssertEqual(decoded?.manga?.count, 1)
        XCTAssertEqual(decoded?.chapters?.count, 1)
        XCTAssertEqual(decoded?.library?.count, 1)
        XCTAssertEqual(decoded?.categories?.count, 1)
        XCTAssertEqual(decoded?.history?.count, 1)
        XCTAssertEqual(decoded?.trackItems?.count, 1)
        XCTAssertEqual(decoded?.updates?.count, 1)
        XCTAssertEqual(decoded?.readingSessions?.count, 1)
    }

    func testJSONFallbackRoundTrip() throws {
        try seedSampleData()
        let backup = try BackupExporter(database: db).export()
        let json = try backup.encodeJSON()
        let decoded = Backup.decode(from: json)
        XCTAssertNotNil(decoded)
        XCTAssertEqual(decoded?.manga?.first?.title, "Backup Manga")
    }

    func testImportRestoresDatabase() throws {
        try seedSampleData()
        let backup = try BackupExporter(database: db).export()
        let data = try backup.encodeBinaryPlist()

        // Fresh DB
        let db2 = try AppDatabase.empty()
        let result = try BackupImporter(database: db2).importFrom(data: data)

        XCTAssertEqual(try db2.manga.getAll().count, 1)
        XCTAssertEqual(try db2.chapter.getAll().count, 1)
        XCTAssertEqual(try db2.library.getAll().count, 1)
        XCTAssertEqual(try db2.history.getAll().count, 1)
        XCTAssertEqual(try db2.category.getAll().count, 1)
        XCTAssertEqual(try db2.track.getAll().count, 1)
        XCTAssertEqual(try db2.mangaUpdate.getAll().count, 1)
        XCTAssertEqual(try db2.readingSession.getAll().count, 1)

        let cats = try db2.category.getForManga(sourceId: "src", mangaId: "manga1")
        XCTAssertEqual(cats.map(\.title), ["Favorites"])

        // source without config is "missing"
        XCTAssertTrue(result.missingSourceIds.contains("src"))
    }

    func testLegacyCategoryStringDecoding() throws {
        let json = """
        {
          "date": 1000,
          "categories": ["Legacy"]
        }
        """.data(using: .utf8)!
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        let backup = try decoder.decode(Backup.self, from: json)
        XCTAssertEqual(backup.categories?.first?.title, "Legacy")
    }

    func testLegacySourceStringDecoding() throws {
        let json = """
        {
          "date": 1000,
          "sources": ["mangadex"]
        }
        """.data(using: .utf8)!
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        let backup = try decoder.decode(Backup.self, from: json)
        XCTAssertEqual(backup.sources?.first?.id, "mangadex")
        XCTAssertNil(backup.sources?.first?.config)
    }

    // MARK: - Seed

    private func seedSampleData() throws {
        let mangaId = MangaID(sourceKey: "src", mangaKey: "manga1")
        _ = try db.manga.create(MangaRecordDTO(
            id: mangaId,
            title: "Backup Manga",
            author: "Author",
            tags: ["action"]
        ))
        try db.library.addToLibrary(manga: MangaRecordDTO(id: mangaId, title: "Backup Manga"))
        _ = try db.category.create(title: "Favorites")
        try db.category.addCategoriesToManga(sourceId: "src", mangaId: "manga1", categories: ["Favorites"])

        let chapterId = ChapterID(sourceKey: "src", mangaKey: "manga1", chapterKey: "ch1")
        _ = try db.chapter.create(ChapterDTO(
            id: chapterId,
            title: "Chapter 1",
            chapterNumber: 1,
            sourceOrder: 0
        ))

        try db.history.setProgress(5, sourceId: "src", mangaId: "manga1", chapterId: "ch1", totalPages: 20)

        try db.readingSession.create(
            chapterId: chapterId,
            startDate: Date(timeIntervalSince1970: 1000),
            endDate: Date(timeIntervalSince1970: 1100),
            pagesRead: 5
        )

        try db.mangaUpdate.create(sourceId: "src", mangaId: "manga1", chapterId: "ch1")

        _ = try db.track.create(
            id: "99",
            trackerId: "mal",
            sourceId: "src",
            mangaId: "manga1",
            title: "Backup Manga"
        )

        _ = try db.source.create(id: "src", apiVersion: "0.6", path: "Sources/src")
    }
}
