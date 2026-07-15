//
//  TrackModelsTests.swift
//  AidokuTrackingTests
//

import AidokuDomain
import AidokuTracking
import XCTest

final class TrackModelsTests: XCTestCase {
    func testTrackStatusEquality() {
        XCTAssertEqual(TrackStatus.reading, TrackStatus(1))
        XCTAssertNotEqual(TrackStatus.reading, TrackStatus.completed)
    }

    func testTrackItemCodable() throws {
        let item = TrackItem(
            id: "1",
            trackerId: "anilist",
            sourceId: "src",
            mangaId: "manga",
            title: "Title",
            state: TrackState(score: 80, status: .reading, lastReadChapter: 12),
            chapterOffset: 2
        )
        let data = try JSONEncoder().encode(item)
        let decoded = try JSONDecoder().decode(TrackItem.self, from: data)
        XCTAssertEqual(decoded, item)
    }

    func testTrackableMangaFromDTO() {
        let dto = MangaDTO(
            id: MangaID(sourceKey: "s", mangaKey: "m"),
            title: "Hello",
            coverURL: "https://example.com/c.jpg"
        )
        let manga = TrackableManga(dto)
        XCTAssertEqual(manga.sourceKey, "s")
        XCTAssertEqual(manga.mangaKey, "m")
        XCTAssertEqual(manga.title, "Hello")
        XCTAssertEqual(manga.uniqueKey, "s.m")
    }

    func testPageTrackUpdateRoundTrip() {
        let chapter = ChapterDTO(
            id: ChapterID(sourceKey: "s", mangaKey: "m", chapterKey: "c1"),
            chapterNumber: 3.5,
            volumeNumber: 1
        )
        let update = PageTrackUpdate(
            trackerId: "komga",
            trackId: "s|m",
            chapter: chapter,
            progress: .init(completed: true, page: 20)
        )
        let restored = update.asChapterDTO(sourceKey: "s", mangaKey: "m")
        XCTAssertEqual(restored.id.chapterKey, "c1")
        XCTAssertEqual(restored.chapterNumber, 3.5)
    }

    func testInMemoryTrackStore() async throws {
        let store = InMemoryTrackStore()
        let item = TrackItem(id: "1", trackerId: "a", sourceId: "s", mangaId: "m", chapterOffset: 0)
        try await store.saveTrack(item)
        XCTAssertTrue(await store.hasTrack(sourceKey: "s", mangaKey: "m"))
        try await store.setChapterOffset(trackerId: "a", sourceKey: "s", mangaKey: "m", chapterOffset: 3)
        let tracks = await store.tracks(sourceKey: "s", mangaKey: "m")
        XCTAssertEqual(tracks.first?.chapterOffset, 3)
        try await store.removeTrack(item)
        XCTAssertFalse(await store.hasTrack(sourceKey: "s", mangaKey: "m"))
    }
}
