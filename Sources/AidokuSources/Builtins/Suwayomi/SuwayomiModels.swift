//
//  SuwayomiModels.swift
//  AidokuSources
//

import AidokuDomain
import Foundation

enum SuwayomiMangaOrderBy: String, Encodable, Sendable {
    case id = "ID"
    case title = "TITLE"
    case inLibraryAt = "IN_LIBRARY_AT"
    case lastFetchedAt = "LAST_FETCHED_AT"
}

enum SuwayomiSortOrder: String, Encodable, Sendable {
    case asc = "ASC"
    case desc = "DESC"
}

struct SuwayomiMangaFilterInput: Encodable, Sendable {
    var and: [SuwayomiMangaFilterInput]?
    var or: [SuwayomiMangaFilterInput]?
    var title: SuwayomiStringFilterInput?
    var artist: SuwayomiStringFilterInput?
    var author: SuwayomiStringFilterInput?
    var genre: SuwayomiStringFilterInput?
}

struct SuwayomiStringFilterInput: Encodable, Sendable {
    var includesInsensitive: String?
    var notIncludesInsensitive: String?

    static func includesInsensitive(_ value: String) -> Self {
        .init(includesInsensitive: value)
    }
}

struct SuwayomiGraphQLErrorResponse: Decodable, Sendable {
    let errors: [GraphQLError]
    struct GraphQLError: Decodable, Sendable {
        let message: String
    }
}

struct SuwayomiMangaResponse: Decodable, Sendable {
    let data: DataContainer
    struct DataContainer: Decodable, Sendable {
        let mangas: MangaConnection
    }
    struct MangaConnection: Decodable, Sendable {
        let nodes: [SuwayomiMangaNode]
    }
}

struct SuwayomiMangaUpdateResponse: Decodable, Sendable {
    let data: DataContainer
    struct DataContainer: Decodable, Sendable {
        let manga: SuwayomiMangaNode
        let chapters: ChapterConnection
    }
    struct ChapterConnection: Decodable, Sendable {
        let nodes: [SuwayomiChapterNode]
    }
}

struct SuwayomiPagesResponse: Decodable, Sendable {
    let data: DataContainer
    struct DataContainer: Decodable, Sendable {
        let fetchChapterPages: Pages
    }
    struct Pages: Decodable, Sendable {
        let pages: [String]
    }
}

struct SuwayomiChapterNode: Decodable, Sendable {
    let id: Int
    let url: String?
    let chapterNumber: Float?
    let name: String?
    let uploadDate: String?
    let scanlator: String?
    let sourceOrder: Int?
    let mangaId: Int

    func intoChapter(baseUrl: URL) -> ChapterEntry {
        ChapterEntry(
            key: "\(id)",
            title: name?.isEmpty == false ? name : nil,
            chapterNumber: chapterNumber,
            dateUploaded: uploadDate.flatMap { Date(suwayomiTimestamp: $0) },
            scanlators: scanlator.flatMap { $0.isEmpty ? nil : [$0] },
            url: url.flatMap { URL(string: $0, relativeTo: baseUrl) }
        )
    }
}

struct SuwayomiMangaNode: Decodable, Sendable {
    let artist: String?
    let author: String?
    let description: String?
    let id: Int?
    let status: String?
    let thumbnailUrl: String?
    let title: String?
    let url: String?
    let genre: [String]?
    let realUrl: String?

    func intoManga(sourceKey: String, baseUrl: URL) -> MangaEntry? {
        guard let id, let title else { return nil }
        let status: PublishingStatus = switch status {
        case "ONGOING": .ongoing
        case "COMPLETED", "PUBLISHING_FINISHED": .completed
        case "CANCELLED": .cancelled
        case "HIATUS", "ON_HIATUS": .hiatus
        default: .unknown
        }
        let urlString = realUrl ?? url
        return MangaEntry(
            sourceKey: sourceKey,
            key: "\(id)",
            title: title,
            cover: thumbnailUrl.flatMap { URL(string: $0, relativeTo: baseUrl)?.absoluteString },
            authors: author.map { [$0] },
            artists: artist.map { [$0] },
            description: description,
            url: urlString.flatMap { URL(string: $0, relativeTo: baseUrl) },
            tags: genre ?? [],
            status: status
        )
    }
}

extension Date {
    init?(suwayomiTimestamp: String) {
        guard let value = Double(suwayomiTimestamp) else { return nil }
        self.init(timeIntervalSince1970: value > 10_000_000_000 ? value / 1000 : value)
    }
}
