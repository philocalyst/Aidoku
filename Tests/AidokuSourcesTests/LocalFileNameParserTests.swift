//
//  LocalFileNameParserTests.swift
//  AidokuSourcesTests
//
//  Representative suite ported from Shared LocalFileNameParserTests / Kavita.
//

import Testing
@testable import AidokuSources

@Suite struct LocalFileNameParserTests {
    @Test(
        "Manga volumes",
        arguments: [
            ("Killing Bites Vol. 0001 Ch. 0001 - Galactica Scanlations (gb)", "1"),
            ("My Girlfriend Is Shobitch v01 - ch. 09 - pg. 008.png", "1"),
            ("Historys Strongest Disciple Kenichi_v11_c90-98.zip", "11"),
            ("Dance in the Vampire Bund v16-17 (Digital) (NiceDragon)", "16-17"),
            ("v001", "1"),
            ("Vol 1", "1"),
            ("vol_356-1", "356"),
            ("No Volume", ""),
            ("Tonikaku Cawaii [Volume 11].cbz", "11"),
            ("Tower Of God S01 014 (CBT) (digital).cbz", "1"),
            ("Kodomo no Jikan vol. 10.cbz", "10"),
            ("幽游白书完全版 第03卷 天下", "3"),
            ("阿衰online 第1册", "1"),
            ("スライム倒して300年、知らないうちにレベルMAXになってました 1巻", "1"),
            ("Kebab Том 1 Глава 3", "1"),
            ("63권#200", "63"),
            ("Nagasarete Airantou - Vol. 30 Ch. 187.5 - Vol.31 Omake", "30"),
            ("Zom 100 - Bucket List of the Dead v01", "1"),
            ("Conquistador_Tome_2", "2"),
        ]
    )
    func testParseMangaVolume(filename: String, expected: String) {
        #expect(
            LocalFileNameParser.parseMangaVolume(from: filename) == expected,
            "Failed for \(filename)"
        )
    }

    @Test(
        "Manga volumes with duplicates",
        arguments: [
            ("One Piece - Vol 2 Ch 1.1 - Volume 4 Omakes", "2"),
            ("Attack on Titan - Vol. 5 Ch. 20 - Vol.10 Special", "5"),
            ("Naruto - Volume 1 Chapter 1 - Volume 2 Preview", "1"),
        ]
    )
    func testParseDuplicateMangaVolume(filename: String, expected: String) {
        #expect(LocalFileNameParser.parseMangaVolume(from: filename) == expected)
    }

    @Test(
        "Manga series titles",
        arguments: [
            ("Killing Bites Vol. 0001 Ch. 0001 - Galactica Scanlations (gb)", "Killing Bites"),
            ("Historys Strongest Disciple Kenichi_v11_c90-98.zip", "Historys Strongest Disciple Kenichi"),
            ("BTOOOM! v01 (2013) (Digital) (Shadowcat-Empire)", "BTOOOM!"),
            ("Dance in the Vampire Bund v16-17 (Digital) (NiceDragon)", "Dance in the Vampire Bund"),
            ("v001", ""),
            ("Beelzebub_172_RHS.zip", "Beelzebub"),
            ("Darling in the FranXX - Volume 01.cbz", "Darling in the FranXX"),
            ("[BAA]_Darker_than_Black_c7.zip", "Darker than Black"),
            ("Tower Of God S01 014 (CBT) (digital).cbz", "Tower Of God"),
            ("Baketeriya ch01-05.zip", "Baketeriya"),
            ("Magi - Ch.252-005.cbz", "Magi"),
            ("Fullmetal Alchemist chapters 101-108.cbz", "Fullmetal Alchemist"),
            ("Noblesse - Episode 406 (52 Pages).7z", "Noblesse"),
            ("Vol. 04 Ch. 054.5", ""),
        ]
    )
    func testParseMangaSeries(filename: String, expected: String) {
        #expect(
            LocalFileNameParser.parseMangaSeries(from: filename) == expected,
            "Failed for \(filename)"
        )
    }

    @Test(
        "Manga chapters",
        arguments: [
            ("Historys Strongest Disciple Kenichi_v11_c90-98.zip", "90-98"),
            ("Killing Bites Vol. 0001 Ch. 0001 - Galactica Scanlations (gb)", "1"),
            ("Beelzebub_172_RHS.zip", "172"),
            ("Green Worldz - Chapter 027", "27"),
            ("Yumekui-Merry_DKThias_Chapter21.zip", "21"),
        ]
    )
    func testParseMangaChapter(filename: String, expected: String) {
        #expect(
            LocalFileNameParser.parseMangaChapter(from: filename) == expected,
            "Failed for \(filename)"
        )
    }

    @Test("Numeric helpers")
    func numericHelpers() {
        #expect(LocalFileNameParser.getMangaVolumeNumber(from: "Series v12 c01") == 12)
        #expect(LocalFileNameParser.getMangaChapterNumber(from: "Series c003") == 3)
        #expect(LocalFileNameParser.getMangaVolumeNumber(from: "NoVol") == nil)
    }

    @Test("Local runner search uses catalog")
    func localRunnerSearch() async throws {
        let catalog = InMemoryLocalCatalog(series: [
            LocalSeriesRecord(
                id: "One Piece",
                title: "One Piece",
                chapters: [
                    LocalChapterRecord(id: "c1", title: "Romance Dawn", chapterNumber: 1, filePath: "/tmp/c1.cbz"),
                ]
            ),
            LocalSeriesRecord(id: "Naruto", title: "Naruto", chapters: []),
        ])
        let runner = LocalSourceRunner(catalog: catalog)
        let all = try await runner.getSearchMangaList(query: nil, page: 1, filters: [])
        #expect(all.entries.count == 2)
        let filtered = try await runner.getSearchMangaList(query: "piece", page: 1, filters: [])
        #expect(filtered.entries.count == 1)
        #expect(filtered.entries[0].title == "One Piece")

        let updated = try await runner.getMangaUpdate(
            manga: filtered.entries[0],
            needsDetails: false,
            needsChapters: true
        )
        #expect(updated.chapters?.count == 1)
        #expect(updated.chapters?.first?.chapterNumber == 1)
    }
}
