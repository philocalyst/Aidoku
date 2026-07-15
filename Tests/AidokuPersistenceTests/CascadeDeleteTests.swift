//
//  CascadeDeleteTests.swift
//  AidokuPersistenceTests
//

import AidokuDomain
import AidokuPersistence
import XCTest

final class CascadeDeleteTests: XCTestCase {
    private var db: AppDatabase!

    override func setUpWithError() throws {
        db = try AppDatabase.empty()
    }

    func testDeletingMangaCascadesLibraryAndChapters() throws {
        let mangaId = MangaID(sourceKey: "s", mangaKey: "m")
        _ = try db.manga.create(MangaRecordDTO(id: mangaId, title: "T"))
        try db.library.addToLibrary(manga: MangaRecordDTO(id: mangaId, title: "T"))
        _ = try db.chapter.create(ChapterDTO(
            id: ChapterID(sourceKey: "s", mangaKey: "m", chapterKey: "c1")
        ))
        _ = try db.category.create(title: "Cat")
        try db.category.addCategoriesToManga(sourceId: "s", mangaId: "m", categories: ["Cat"])

        try db.manga.remove(sourceId: "s", mangaId: "m")

        XCTAssertFalse(try db.manga.has(sourceId: "s", mangaId: "m"))
        XCTAssertFalse(try db.library.has(sourceId: "s", mangaId: "m"))
        XCTAssertTrue(try db.chapter.get(sourceId: "s", mangaId: "m").isEmpty)
        // category itself remains
        XCTAssertTrue(try db.category.has(title: "Cat"))
        XCTAssertTrue(try db.category.getForManga(sourceId: "s", mangaId: "m").isEmpty)
    }

    func testDeletingChapterCascadesMangaUpdate() throws {
        let mangaId = MangaID(sourceKey: "s", mangaKey: "m")
        _ = try db.manga.create(MangaRecordDTO(id: mangaId, title: "T"))
        _ = try db.chapter.create(ChapterDTO(
            id: ChapterID(sourceKey: "s", mangaKey: "m", chapterKey: "c1")
        ))
        try db.mangaUpdate.create(sourceId: "s", mangaId: "m", chapterId: "c1")
        XCTAssertEqual(try db.mangaUpdate.getAll().count, 1)

        try db.chapter.removeChapters(sourceId: "s", mangaId: "m")
        XCTAssertTrue(try db.mangaUpdate.getAll().isEmpty)
    }

    func testDeletingHistoryCascadesSessions() throws {
        try db.readingSession.create(
            chapterId: ChapterID(sourceKey: "s", mangaKey: "m", chapterKey: "c1"),
            startDate: Date(timeIntervalSince1970: 1),
            endDate: Date(timeIntervalSince1970: 10),
            pagesRead: 5
        )
        XCTAssertEqual(try db.readingSession.getAll().count, 1)

        try db.history.remove(sourceId: "s", mangaId: "m")
        XCTAssertTrue(try db.readingSession.getAll().isEmpty)
    }

    func testDeletingCategoryCascadesLinks() throws {
        let mangaId = MangaID(sourceKey: "s", mangaKey: "m")
        _ = try db.manga.create(MangaRecordDTO(id: mangaId, title: "T"))
        try db.library.addToLibrary(manga: MangaRecordDTO(id: mangaId, title: "T"))
        _ = try db.category.create(title: "X")
        try db.category.addCategoriesToManga(sourceId: "s", mangaId: "m", categories: ["X"])
        XCTAssertEqual(try db.library.getAll(category: "X").count, 1)

        try db.category.remove(title: "X")
        XCTAssertTrue(try db.library.getAll(category: "X").isEmpty)
        // library manga remains
        XCTAssertTrue(try db.library.has(sourceId: "s", mangaId: "m"))
    }

    func testClearHistoryExcludingLibrary() throws {
        let inLib = MangaID(sourceKey: "s", mangaKey: "in")
        let outLib = MangaID(sourceKey: "s", mangaKey: "out")
        _ = try db.manga.create(MangaRecordDTO(id: inLib, title: "In"))
        _ = try db.manga.create(MangaRecordDTO(id: outLib, title: "Out"))
        try db.library.addToLibrary(manga: MangaRecordDTO(id: inLib, title: "In"))

        _ = try db.history.getOrCreate(sourceId: "s", mangaId: "in", chapterId: "c1")
        _ = try db.history.getOrCreate(sourceId: "s", mangaId: "out", chapterId: "c1")

        try db.history.clearExcludingLibrary()
        XCTAssertTrue(try db.history.has(sourceId: "s", mangaId: "in", chapterId: "c1"))
        XCTAssertFalse(try db.history.has(sourceId: "s", mangaId: "out", chapterId: "c1"))
    }
}
