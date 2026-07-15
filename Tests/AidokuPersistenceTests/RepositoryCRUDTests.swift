//
//  RepositoryCRUDTests.swift
//  AidokuPersistenceTests
//

import AidokuDomain
import AidokuPersistence
import XCTest

final class RepositoryCRUDTests: XCTestCase {
    private var db: AppDatabase!

    override func setUpWithError() throws {
        db = try AppDatabase.empty()
    }

    // MARK: - Manga

    func testMangaCRUD() throws {
        let id = MangaID(sourceKey: "test", mangaKey: "manga-1")
        let created = try db.manga.create(MangaRecordDTO(
            id: id,
            title: "One Piece",
            author: "Oda",
            tags: ["shonen", "pirate"],
            status: .ongoing,
            contentRating: .safe,
            viewerRaw: ViewerRaw.rightToLeft.rawValue
        ))
        XCTAssertEqual(created.title, "One Piece")
        XCTAssertEqual(created.tags, ["shonen", "pirate"])
        XCTAssertEqual(created.viewer, .rtl)

        XCTAssertTrue(try db.manga.has(sourceId: "test", mangaId: "manga-1"))
        XCTAssertEqual(try db.manga.getAll().count, 1)

        var updated = created
        updated.title = "One Piece (Edited)"
        updated.editedKeys = [.title]
        let result = try db.manga.updateDetails(updated, override: false)
        XCTAssertEqual(result?.title, "One Piece (Edited)")

        // non-override should not overwrite title when edited key set and different source fields
        var remote = created
        remote.title = "Remote Title"
        remote.author = "New Author"
        let after = try db.manga.updateDetails(remote, override: false)
        // title is edited so stays; author not edited so updates
        XCTAssertEqual(after?.title, "One Piece (Edited)")
        XCTAssertEqual(after?.author, "New Author")

        let prev = try db.manga.setCover(sourceId: "test", mangaId: "manga-1", coverUrl: "https://cover.png")
        XCTAssertNil(prev)
        XCTAssertTrue(try db.manga.hasEditedKey(sourceId: "test", mangaId: "manga-1", key: .cover))

        try db.manga.remove(sourceId: "test", mangaId: "manga-1")
        XCTAssertFalse(try db.manga.has(sourceId: "test", mangaId: "manga-1"))
    }

    // MARK: - Chapter

    func testChapterSetAndCounts() throws {
        let mangaId = MangaID(sourceKey: "src", mangaKey: "m1")
        _ = try db.manga.create(MangaRecordDTO(id: mangaId, title: "M"))

        let chapters: [ChapterDTO] = (1...5).map { i in
            ChapterDTO(
                id: ChapterID(sourceKey: "src", mangaKey: "m1", chapterKey: "c\(i)"),
                title: "Ch \(i)",
                chapterNumber: Float(i),
                language: i <= 3 ? "en" : "ja",
                sourceOrder: i - 1
            )
        }
        let created = try db.chapter.setChapters(chapters, sourceId: "src", mangaId: "m1")
        XCTAssertEqual(created.count, 5)
        XCTAssertEqual(try db.chapter.get(sourceId: "src", mangaId: "m1").count, 5)

        XCTAssertEqual(try db.chapter.unreadCount(sourceId: "src", mangaId: "m1"), 5)
        XCTAssertEqual(try db.chapter.unreadCount(sourceId: "src", mangaId: "m1", lang: "en"), 3)

        _ = try db.history.setCompleted(sourceId: "src", mangaId: "m1", chapterIds: ["c1", "c2"])
        XCTAssertEqual(try db.chapter.unreadCount(sourceId: "src", mangaId: "m1"), 3)
        XCTAssertEqual(try db.chapter.readCount(sourceId: "src", mangaId: "m1"), 2)

        // Update list: remove c5, add c6
        let newList = Array(chapters.prefix(4)) + [
            ChapterDTO(
                id: ChapterID(sourceKey: "src", mangaKey: "m1", chapterKey: "c6"),
                title: "Ch 6",
                chapterNumber: 6,
                sourceOrder: 4
            )
        ]
        _ = try db.chapter.setChapters(newList, sourceId: "src", mangaId: "m1")
        let ids = try db.chapter.get(sourceId: "src", mangaId: "m1").map(\.id.chapterKey)
        XCTAssertFalse(ids.contains("c5"))
        XCTAssertTrue(ids.contains("c6"))
    }

    // MARK: - History

    func testHistoryProgressAndReadingMap() throws {
        let mangaId = MangaID(sourceKey: "s", mangaKey: "m")
        _ = try db.manga.create(MangaRecordDTO(id: mangaId, title: "T"))
        _ = try db.chapter.create(ChapterDTO(
            id: ChapterID(sourceKey: "s", mangaKey: "m", chapterKey: "c1"),
            chapterNumber: 1
        ))

        try db.history.setProgress(3, sourceId: "s", mangaId: "m", chapterId: "c1", totalPages: 20)
        let progress = try db.history.getProgress(sourceId: "s", mangaId: "m", chapterId: "c1")
        XCTAssertEqual(progress.progress, 3)
        XCTAssertFalse(progress.completed)

        _ = try db.history.setCompleted(sourceId: "s", mangaId: "m", chapterIds: ["c1"])
        let map = try db.history.getReadingHistory(sourceId: "s", mangaId: "m")
        XCTAssertEqual(map["c1"]?.page, -1)

        try db.history.remove(sourceId: "s", mangaId: "m", chapterIds: ["c1"])
        XCTAssertFalse(try db.history.has(sourceId: "s", mangaId: "m", chapterId: "c1"))
    }

    // MARK: - Library + Categories

    func testLibraryAndCategories() throws {
        let mangaId = MangaID(sourceKey: "s", mangaKey: "m")
        try db.library.addToLibrary(manga: MangaRecordDTO(id: mangaId, title: "Lib Manga"))
        XCTAssertTrue(try db.library.has(sourceId: "s", mangaId: "m"))

        _ = try db.category.create(title: "Reading")
        _ = try db.category.create(title: "Completed")
        try db.category.addCategoriesToManga(sourceId: "s", mangaId: "m", categories: ["Reading"])

        let cats = try db.category.getForManga(sourceId: "s", mangaId: "m")
        XCTAssertEqual(cats.map(\.title), ["Reading"])

        let filtered = try db.library.getAll(category: "Reading")
        XCTAssertEqual(filtered.count, 1)

        let entries = try db.library.getEntries()
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries[0].manga.title, "Lib Manga")
        XCTAssertEqual(entries[0].categoryTitles, ["Reading"])

        try db.category.setMangaCategories(sourceId: "s", mangaId: "m", categories: ["Completed"])
        XCTAssertEqual(try db.category.getForManga(sourceId: "s", mangaId: "m").map(\.title), ["Completed"])

        try db.category.rename(title: "Completed", newTitle: "Done")
        XCTAssertTrue(try db.category.has(title: "Done"))

        try db.category.move(title: "Reading", toPosition: 1)
        let titles = try db.category.getTitles()
        XCTAssertEqual(titles.count, 2)

        try db.library.setOpened(sourceId: "s", mangaId: "m")
        try db.library.setRead(sourceId: "s", mangaId: "m")
        let lib = try db.library.get(sourceId: "s", mangaId: "m")
        XCTAssertNotNil(lib?.lastRead)
    }

    // MARK: - Track

    func testTrackCRUD() throws {
        _ = try db.track.create(
            id: "remote-1",
            trackerId: "anilist",
            sourceId: "s",
            mangaId: "m",
            title: "Title",
            chapterOffset: 2
        )
        XCTAssertTrue(try db.track.has(trackerId: "anilist", sourceId: "s", mangaId: "m"))
        try db.track.setChapterOffset(trackerId: "anilist", sourceId: "s", mangaId: "m", chapterOffset: 5)
        XCTAssertEqual(try db.track.get(trackerId: "anilist", sourceId: "s", mangaId: "m")?.chapterOffset, 5)
        try db.track.remove(trackerId: "anilist", sourceId: "s", mangaId: "m")
        XCTAssertFalse(try db.track.has(sourceId: "s", mangaId: "m"))
    }

    // MARK: - Source

    func testSourceCRUD() throws {
        _ = try db.source.create(id: "local.xyz", apiVersion: "0.7", path: "Sources/local", listing: 1)
        XCTAssertTrue(try db.source.has(id: "local.xyz"))
        try db.source.setListing(sourceId: "local.xyz", listing: 2)
        XCTAssertEqual(try db.source.getListing(sourceId: "local.xyz"), 2)
        try db.source.remove(id: "local.xyz")
        XCTAssertFalse(try db.source.has(id: "local.xyz"))
    }

    // MARK: - Manga updates

    func testMangaUpdates() throws {
        let mangaId = MangaID(sourceKey: "s", mangaKey: "m")
        _ = try db.manga.create(MangaRecordDTO(id: mangaId, title: "T"))
        _ = try db.chapter.create(ChapterDTO(
            id: ChapterID(sourceKey: "s", mangaKey: "m", chapterKey: "c1")
        ))

        try db.mangaUpdate.create(sourceId: "s", mangaId: "m", chapterId: "c1")
        try db.mangaUpdate.create(sourceId: "s", mangaId: "m", chapterId: "c1") // no-op
        XCTAssertEqual(try db.mangaUpdate.getAll().count, 1)

        let unviewed = try db.mangaUpdate.getUnviewed(sourceId: "s", mangaId: "m")
        XCTAssertEqual(unviewed.count, 1)

        let marked = try db.mangaUpdate.setViewed(sourceId: "s", mangaId: "m")
        XCTAssertEqual(marked.count, 1)
        XCTAssertTrue(marked[0].viewed)
        XCTAssertTrue(try db.mangaUpdate.getUnviewed(sourceId: "s", mangaId: "m").isEmpty)

        try db.mangaUpdate.remove(updates: [ChapterID(sourceKey: "s", mangaKey: "m", chapterKey: "c1")])
        XCTAssertTrue(try db.mangaUpdate.getAll().isEmpty)
    }

    // MARK: - Local file info

    func testLocalFileInfo() throws {
        let mangaId = MangaID(sourceKey: "local", mangaKey: "series")
        _ = try db.manga.create(MangaRecordDTO(id: mangaId, title: "Local"))
        let info = try db.localFileInfo.createForManga(
            path: "Local/series.cbz",
            mangaId: mangaId,
            dateCreated: Date(timeIntervalSince1970: 1000)
        )
        XCTAssertEqual(info.path, "Local/series.cbz")
        XCTAssertEqual(try db.localFileInfo.getForManga(sourceId: "local", mangaId: "series")?.id, info.id)

        // remove manga with file info only drops library
        try db.library.addToLibrary(manga: MangaRecordDTO(id: mangaId, title: "Local"))
        try db.manga.remove(sourceId: "local", mangaId: "series")
        XCTAssertTrue(try db.manga.has(sourceId: "local", mangaId: "series"))
        XCTAssertFalse(try db.library.has(sourceId: "local", mangaId: "series"))
    }

    // MARK: - Reading sessions

    func testReadingSessions() throws {
        try db.readingSession.create(
            chapterId: ChapterID(sourceKey: "s", mangaKey: "m", chapterKey: "c1"),
            startDate: Date(timeIntervalSince1970: 100),
            endDate: Date(timeIntervalSince1970: 200),
            pagesRead: 12
        )
        XCTAssertEqual(try db.readingSession.getAll().count, 1)
        XCTAssertTrue(try db.history.has(sourceId: "s", mangaId: "m", chapterId: "c1"))
    }

    // MARK: - Domain mapping

    func testDomainMapping() throws {
        let dto = MangaRecordDTO(
            id: MangaID(sourceKey: "a", mangaKey: "b"),
            title: "X",
            contentRating: .nsfw,
            viewerRaw: 2
        )
        let domain = dto.toDomain()
        XCTAssertEqual(domain.contentRating, .nsfw)
        XCTAssertEqual(domain.viewer, .ltr)

        let chapter = ChapterDTO(
            id: ChapterID(sourceKey: "a", mangaKey: "b", chapterKey: "c"),
            chapterNumber: 1.5,
            volumeNumber: 2,
            locked: true
        )
        let record = ChapterRecord.from(domain: chapter)
        XCTAssertEqual(record.toDomain(), chapter)
    }
}
