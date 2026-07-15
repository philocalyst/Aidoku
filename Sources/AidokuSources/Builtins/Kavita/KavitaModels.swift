//
//  KavitaModels.swift
//  AidokuSources
//

import AidokuDomain
import Foundation

struct KavitaErrorResponse: Codable, Sendable {
    let title: String
    let status: Int
}

enum KavitaFilterField: Int, Codable, Sendable {
    case none = -1
    case summary = 0
    case seriesName = 1
    case publicationStatus = 2
    case languages = 3
    case ageRating = 4
    case tags = 6
    case genres = 18
    case libraries = 19
    case formats = 21
}

enum KavitaSortField: Int, Codable, Sendable {
    case sortName = 1
    case createdDate = 2
    case lastModifiedDate = 3
    case lastChapterAdded = 4
    case timeToRead = 5
    case releaseYear = 6
    case readProgress = 7
    case averageRating = 8
    case random = 9
}

struct KavitaFilterV2: Codable, Sendable {
    enum Comparison: Int, Codable, Sendable {
        case equal = 0
        case contains = 5
        case notEqual = 9
    }

    enum Combination: Int, Codable, Sendable {
        case or = 0
        case and = 1
    }

    struct Statement: Codable, Sendable {
        let comparison: Comparison
        let field: KavitaFilterField
        let value: String
    }

    struct SortOptions: Codable, Sendable {
        let sortField: KavitaSortField
        let isAscending: Bool
    }

    var name: String?
    var statements: [Statement] = []
    var combination: Combination = .and
    var sortOptions: SortOptions?
    var limitTo: Int = 0
}

struct KavitaSeries: Codable, Sendable {
    let id: Int
    let libraryId: Int
    let name: String
}

struct KavitaSeriesMetadata: Codable, Sendable {
    let summary: String?
    let genres: [KavitaNamedEntity]?
    let tags: [KavitaNamedEntity]?
    let writers: [KavitaNamedEntity]?
    let coverArtists: [KavitaNamedEntity]?
    let publicationStatus: Int?
}

struct KavitaNamedEntity: Codable, Sendable {
    let id: Int?
    let title: String?
    let name: String?

    var resolvedName: String { title ?? name ?? "" }
}

struct KavitaVolume: Codable, Sendable {
    struct Chapter: Codable, Sendable {
        let id: Int
        let range: String?
        let number: String?
        let pages: Int
        let title: String?
        let created: Date?
        let releaseDate: Date?
        let isSpecial: Bool?
    }

    let id: Int
    let name: String?
    let number: Int?
    let chapters: [Chapter]
    let created: Date?
}

extension KavitaSeries {
    func intoManga(sourceKey: String, baseUrl: URL, apiKey: String, metadata: KavitaSeriesMetadata? = nil) -> MangaEntry {
        let cover = URL(
            string: "api/image/series-cover?seriesId=\(id)&apiKey=\(apiKey)",
            relativeTo: baseUrl
        )?.absoluteString
        let status: PublishingStatus = switch metadata?.publicationStatus {
        case 0: .ongoing
        case 1: .hiatus
        case 2: .completed
        case 3: .cancelled
        case 4: .completed
        default: .unknown
        }
        return MangaEntry(
            sourceKey: sourceKey,
            key: "\(id)",
            title: name,
            cover: cover,
            authors: metadata?.writers?.map(\.resolvedName),
            artists: metadata?.coverArtists?.map(\.resolvedName),
            description: metadata?.summary,
            tags: (metadata?.genres?.map(\.resolvedName) ?? []) + (metadata?.tags?.map(\.resolvedName) ?? []),
            status: status
        )
    }
}

extension KavitaVolume {
    func intoChapters(baseUrl: URL, apiKey: String) -> [ChapterEntry] {
        chapters.map { chapter in
            ChapterEntry(
                key: "\(chapter.id)",
                title: chapter.title ?? chapter.range ?? chapter.number,
                chapterNumber: chapter.number.flatMap { Float($0) },
                volumeNumber: number.map { Float($0) },
                dateUploaded: chapter.releaseDate ?? chapter.created ?? created,
                thumbnail: URL(
                    string: "api/image/chapter-cover?chapterId=\(chapter.id)&apiKey=\(apiKey)",
                    relativeTo: baseUrl
                )?.absoluteString
            )
        }
    }
}
