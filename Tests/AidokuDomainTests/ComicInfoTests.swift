//
//  ComicInfoTests.swift
//  AidokuDomainTests
//

import AidokuDomain
import XCTest

final class ComicInfoTests: XCTestCase {
    func testParseXML() throws {
        let comicInfoXML = """
        <?xml version="1.0" encoding="UTF-8"?>
        <ComicInfo>
          <Title>Title</Title>
          <Series>Series</Series>
          <Number>11</Number>
          <Volume>20</Volume>
          <Summary>Summary</Summary>
          <Year>2020</Year>
          <Month>10</Month>
          <Day>1</Day>
          <Writer>Writer</Writer>
          <Penciller>Penciller 1, Penciller 2</Penciller>
          <Genre>Genre</Genre>
          <Web>https://aidoku.app</Web>
          <LanguageISO>en</LanguageISO>
          <Manga>YesAndRightToLeft</Manga>
          <AgeRating>Everyone</AgeRating>
        </ComicInfo>
        """
        let parsed = try XCTUnwrap(ComicInfo.load(xmlString: comicInfoXML))
        XCTAssertEqual(parsed.title, "Title")
        XCTAssertEqual(parsed.series, "Series")
        XCTAssertEqual(parsed.number, "11")
        XCTAssertEqual(parsed.volume, 20)
        XCTAssertEqual(parsed.summary, "Summary")
        XCTAssertEqual(parsed.penciller, "Penciller 1, Penciller 2")
        XCTAssertEqual(parsed.manga, .yesAndRightToLeft)
        XCTAssertEqual(parsed.ageRating, .everyone)
    }

    func testExportRoundTrip() throws {
        let original = ComicInfo(
            title: "T",
            series: "S",
            number: "1.5",
            volume: 2,
            summary: "Sum & <more>",
            year: 2025,
            month: 7,
            day: 15,
            writer: "Author",
            languageIso: "en",
            manga: .yesAndRightToLeft,
            ageRating: .m15Plus
        )
        let xml = original.export()
        let reparsed = try XCTUnwrap(ComicInfo.load(xmlString: xml))
        XCTAssertEqual(reparsed.title, "T")
        XCTAssertEqual(reparsed.series, "S")
        XCTAssertEqual(reparsed.number, "1.5")
        XCTAssertEqual(reparsed.volume, 2)
        XCTAssertEqual(reparsed.summary, "Sum & <more>")
        XCTAssertEqual(reparsed.year, 2025)
        XCTAssertEqual(reparsed.manga, .yesAndRightToLeft)
        XCTAssertEqual(reparsed.ageRating, .m15Plus)
    }

    func testLoadFromMangaAndChapter() throws {
        let manga = MangaDTO(
            id: MangaID(sourceKey: "sourceKey", mangaKey: "mangaKey"),
            title: "Series",
            author: "Author 1, Author 2",
            artist: "Artist 1, Artist 2",
            description: "Summary",
            tags: ["Tag 1", "Tag 2"],
            url: "https://aidoku.app",
            contentRating: .safe,
            viewer: .rtl
        )
        var components = DateComponents()
        components.year = 2025
        components.month = 12
        components.day = 5
        let date = try XCTUnwrap(Calendar.current.date(from: components))
        let chapter = ChapterDTO(
            id: ChapterID(sourceKey: "sourceKey", mangaKey: "mangaKey", chapterKey: "chapterKey"),
            title: "Title",
            chapterNumber: 5.5,
            volumeNumber: 10,
            language: "en",
            dateUploaded: date
        )
        let comicInfo = ComicInfo.load(manga: manga, chapter: chapter)
        XCTAssertEqual(comicInfo.series, "Series")
        XCTAssertEqual(comicInfo.number, "5.5")
        XCTAssertEqual(comicInfo.volume, 10)
        XCTAssertEqual(comicInfo.title, "Title")
        XCTAssertEqual(comicInfo.penciller, "Artist 1, Artist 2")
        XCTAssertEqual(comicInfo.web, "https://aidoku.app")
        XCTAssertEqual(comicInfo.year, 2025)
        XCTAssertEqual(comicInfo.month, 12)
        XCTAssertEqual(comicInfo.day, 5)
        XCTAssertEqual(comicInfo.manga, .yesAndRightToLeft)

        let reparsedManga = try XCTUnwrap(comicInfo.toMangaDTO())
        XCTAssertEqual(reparsedManga.sourceKey, manga.sourceKey)
        XCTAssertEqual(reparsedManga.mangaKey, manga.mangaKey)
        XCTAssertEqual(reparsedManga.title, manga.title)
        XCTAssertEqual(reparsedManga.viewer, .rtl)

        let reparsedChapter = try XCTUnwrap(comicInfo.toChapterDTO())
        XCTAssertEqual(reparsedChapter.chapterKey, chapter.chapterKey)
        XCTAssertEqual(reparsedChapter.chapterNumber, 5.5)
        XCTAssertEqual(reparsedChapter.volumeNumber, 10)
    }

    func testExtraDataRoundTrip() throws {
        let notes = try XCTUnwrap(ComicInfo.makeNotes(from: .init(
            sourceKey: "s",
            mangaKey: "m",
            chapterKey: "c"
        )))
        let info = ComicInfo(notes: notes)
        let extra = try XCTUnwrap(info.extraData())
        XCTAssertEqual(extra.sourceKey, "s")
        XCTAssertEqual(extra.mangaKey, "m")
        XCTAssertEqual(extra.chapterKey, "c")
    }
}
