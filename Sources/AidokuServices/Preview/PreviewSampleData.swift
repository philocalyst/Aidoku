//
//  PreviewSampleData.swift
//  AidokuServices
//

import AidokuDomain
import Foundation

public enum PreviewSampleData {
    public static let localSource = SourceDescriptor(
        id: SourceID("local"),
        name: "Local Files",
        version: 1,
        languages: ["multi"]
    )

    public static let demoSource = SourceDescriptor(
        id: SourceID("demo"),
        name: "Demo Source",
        version: 3,
        languages: ["en"]
    )

    public static let komgaSource = SourceDescriptor(
        id: SourceID("komga"),
        name: "Komga",
        version: 2,
        languages: ["multi"]
    )

    public static let externalCatalog: [SourceDescriptor] = [
        SourceDescriptor(id: SourceID("ext.alpha"), name: "Alpha Scans", version: 5, languages: ["en"]),
        SourceDescriptor(id: SourceID("ext.beta"), name: "Beta Comics", version: 2, languages: ["ja"]),
        SourceDescriptor(id: SourceID("ext.gamma"), name: "Gamma Webtoons", version: 8, languages: ["ko"]),
    ]

    public static func manga(
        key: String,
        title: String,
        author: String = "Demo Author",
        tags: [String] = ["Action", "Adventure", "Demo"]
    ) -> MangaDTO {
        MangaDTO(
            id: MangaID(sourceKey: "demo", mangaKey: key),
            title: title,
            author: author,
            artist: author,
            description: """
            **\(title)** is sample series data used by the SwiftCrossUI shell.

            It demonstrates cover grids, detail headers, expandable descriptions,
            and chapter lists without requiring a live source backend.
            """,
            tags: tags,
            coverURL: nil,
            status: .ongoing,
            contentRating: .safe,
            viewer: .rtl
        )
    }

    public static let sampleManga = manga(key: "sample-1", title: "Sample Series", author: "Aidoku")

    public static let catalog: [MangaDTO] = [
        manga(key: "one", title: "Crimson Blade", tags: ["Action", "Fantasy"]),
        manga(key: "two", title: "Moonlit Archive", author: "Y. Mori", tags: ["Mystery", "Drama"]),
        manga(key: "three", title: "Neon Harbor", tags: ["Sci-Fi", "Action"]),
        manga(key: "four", title: "Paper Planes", author: "H. Lane", tags: ["Slice of Life"]),
        manga(key: "five", title: "Silent Orchestra", tags: ["Drama", "Music"]),
        manga(key: "six", title: "Glass Garden", author: "R. Vale", tags: ["Romance", "Fantasy"]),
        sampleManga,
    ]

    public static func chapters(for manga: MangaDTO, count: Int = 24) -> [ChapterDTO] {
        (1...count).reversed().map { n in
            ChapterDTO(
                id: ChapterID(
                    sourceID: manga.id.sourceID,
                    mangaKey: manga.id.mangaKey,
                    chapterKey: "ch-\(n)"
                ),
                title: "Chapter \(n)",
                chapterNumber: Float(n),
                language: "en",
                scanlator: "Demo Group",
                dateUploaded: Date().addingTimeInterval(Double(-n) * 86_400),
                sourceOrder: count - n
            )
        }
    }

    public static let sampleChapters: [ChapterDTO] = chapters(for: sampleManga, count: 12)

    public static var chaptersByManga: [MangaID: [ChapterDTO]] {
        Dictionary(uniqueKeysWithValues: catalog.map { ($0.id, chapters(for: $0)) })
    }

    public static let sampleLibraryEntry = LibraryEntry(
        manga: catalog[0],
        unreadCount: 3,
        categoryTitles: ["Reading"]
    )

    public static let libraryEntries: [LibraryEntry] = [
        LibraryEntry(manga: catalog[0], unreadCount: 3, categoryTitles: ["Reading"]),
        LibraryEntry(manga: catalog[1], unreadCount: 0, categoryTitles: ["Completed"]),
        LibraryEntry(manga: catalog[2], unreadCount: 12, categoryTitles: ["Reading"]),
        LibraryEntry(manga: catalog[3], unreadCount: 1, categoryTitles: []),
        LibraryEntry(manga: catalog[4], unreadCount: 5, categoryTitles: ["Reading"]),
        LibraryEntry(manga: catalog[5], unreadCount: 0, categoryTitles: ["On Hold"]),
    ]

    public static var historyEntries: [ChapterHistoryEntry] {
        libraryEntries.prefix(4).enumerated().map { index, entry in
            let chapter = chapters(for: entry.manga, count: 5)[0]
            return ChapterHistoryEntry(
                chapterID: chapter.id,
                progress: ReadingProgress(
                    page: index == 0 ? 12 : -1,
                    date: Date().addingTimeInterval(Double(-index) * 3_600),
                    completed: index > 1
                )
            )
        }
    }
}
