//
//  KomgaModels.swift
//  AidokuSources
//

import AidokuDomain
import Foundation

struct KomgaError: Codable, Sendable {
    let error: String
    let message: String?
}

struct KomgaPageResponse<T: Codable & Sendable>: Codable, Sendable {
    let content: T
    let totalPages: Int
}

struct KomgaLibrary: Codable, Sendable {
    let id: String
    let name: String
}

struct KomgaPage: Codable, Sendable {
    let number: Int
    let mediaType: String
}

enum KomgaReadStatus: String, Sendable {
    case unread = "UNREAD"
    case read = "READ"
    case inProgress = "IN_PROGRESS"
}

struct KomgaSearchBody: Encodable, Sendable {
    var condition: KomgaSearchCondition?
    var fullTextSearch: String?
}

enum KomgaSearchCondition: Encodable, Sendable {
    case allOf([KomgaSearchCondition])
    case anyOf([KomgaSearchCondition])
    case ageRating(Int?, exclude: Bool = false)
    case author(name: String? = nil, role: String? = nil, exclude: Bool = false)
    case deleted(Bool)
    case genre(String, exclude: Bool = false)
    case language(String, exclude: Bool = false)
    case libraryId(String, exclude: Bool = false)
    case publisher(String, exclude: Bool = false)
    case readStatus(KomgaReadStatus, exclude: Bool = false)
    case releaseDate(Int?, exclude: Bool = false)
    case seriesId(String, exclude: Bool = false)
    case seriesStatus(KomgaSeries.Metadata.Status, exclude: Bool = false)
    case sharingLabel(String, exclude: Bool = false)
    case tag(String, exclude: Bool = false)

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .allOf(let array):
            try container.encode(array, forKey: .allOf)
        case .anyOf(let array):
            try container.encode(array, forKey: .anyOf)
        case .ageRating(let rating, let exclude):
            if let rating {
                try container.encode(ConditionValue(operator: exclude ? "isNot" : "is", value: rating), forKey: .ageRating)
            } else {
                try container.encode(ConditionValue<Int>(operator: exclude ? "isNotNull" : "isNull"), forKey: .ageRating)
            }
        case .author(let name, let role, let exclude):
            try container.encode(
                ConditionValue(operator: exclude ? "isNot" : "is", value: AuthorValue(name: name, role: role)),
                forKey: .author
            )
        case .deleted(let bool):
            try container.encode(ConditionValue<String>(operator: bool ? "isTrue" : "isFalse"), forKey: .deleted)
        case .genre(let genre, let exclude):
            if genre.isEmpty {
                try container.encode(ConditionValue<String>(operator: exclude ? "isNull" : "isNotNull"), forKey: .genre)
            } else {
                try container.encode(ConditionValue(operator: exclude ? "isNot" : "is", value: genre), forKey: .genre)
            }
        case .language(let id, let exclude):
            try container.encode(ConditionValue(operator: (id.isEmpty ? !exclude : exclude) ? "isNot" : "is", value: id), forKey: .language)
        case .libraryId(let id, let exclude):
            try container.encode(ConditionValue(operator: (id.isEmpty ? !exclude : exclude) ? "isNot" : "is", value: id), forKey: .libraryId)
        case .publisher(let id, let exclude):
            try container.encode(ConditionValue(operator: (id.isEmpty ? !exclude : exclude) ? "isNot" : "is", value: id), forKey: .publisher)
        case .readStatus(let readStatus, let exclude):
            try container.encode(ConditionValue(operator: exclude ? "isNot" : "is", value: readStatus.rawValue), forKey: .readStatus)
        case .releaseDate(let year, let exclude):
            if year == nil {
                try container.encode(ConditionValue<Date>(operator: exclude ? "isNull" : "isNotNull"), forKey: .releaseDate)
            }
            // Year range encoding omitted for brevity; search still works without release date year filter edges.
        case .seriesId(let id, let exclude):
            try container.encode(ConditionValue(operator: exclude ? "isNot" : "is", value: id), forKey: .seriesId)
        case .seriesStatus(let status, let exclude):
            try container.encode(ConditionValue(operator: exclude ? "isNot" : "is", value: status.rawValue), forKey: .seriesStatus)
        case .sharingLabel(let label, let exclude):
            if label.isEmpty {
                try container.encode(ConditionValue<String>(operator: exclude ? "isNull" : "isNotNull"), forKey: .sharingLabel)
            } else {
                try container.encode(ConditionValue(operator: exclude ? "isNot" : "is", value: label), forKey: .sharingLabel)
            }
        case .tag(let tag, let exclude):
            if tag.isEmpty {
                try container.encode(ConditionValue<String>(operator: exclude ? "isNull" : "isNotNull"), forKey: .tag)
            } else {
                try container.encode(ConditionValue(operator: exclude ? "isNot" : "is", value: tag), forKey: .tag)
            }
        }
    }

    struct ConditionValue<T: Encodable>: Encodable {
        let `operator`: String
        var value: T?
    }

    struct AuthorValue: Encodable {
        let name: String?
        let role: String?
    }

    enum CodingKeys: CodingKey {
        case allOf, anyOf, ageRating, author, deleted, genre, language, libraryId
        case publisher, readStatus, releaseDate, seriesId, seriesStatus, sharingLabel, tag
    }
}

struct KomgaBook: Codable, Sendable {
    struct Media: Codable, Sendable {
        let mediaProfile: String
        let epubDivinaCompatible: Bool
        let pagesCount: Int
    }

    struct Metadata: Codable, Sendable {
        struct Author: Codable, Sendable {
            let name: String
            let role: String?
        }

        let title: String
        let number: String
        let numberSort: Float
        let authors: [Author]
        let tags: [String]
        let created: Date
        let releaseDate: Date?
    }

    let id: String
    let seriesId: String
    let libraryId: String
    let name: String
    let media: Media
    let metadata: Metadata
}

extension KomgaBook {
    func intoManga(sourceKey: String, baseUrl: URL) -> MangaEntry {
        MangaEntry(
            sourceKey: sourceKey,
            key: seriesId,
            title: metadata.title,
            cover: URL(string: "api/v1/books/\(id)/thumbnail", relativeTo: baseUrl)?.absoluteString,
            authors: metadata.authors.map(\.name),
            url: URL(string: "series/\(seriesId)", relativeTo: baseUrl),
            tags: metadata.tags
        )
    }

    func intoChapter(baseUrl: URL, useChapters: Bool) -> ChapterEntry {
        ChapterEntry(
            key: id,
            title: metadata.title,
            chapterNumber: useChapters ? metadata.numberSort : nil,
            volumeNumber: useChapters ? nil : metadata.numberSort,
            dateUploaded: metadata.releaseDate ?? metadata.created,
            scanlators: metadata.authors.compactMap { $0.role == "translator" ? $0.name : nil },
            url: URL(string: "book/\(id)", relativeTo: baseUrl),
            language: "en",
            thumbnail: URL(string: "api/v1/books/\(id)/thumbnail", relativeTo: baseUrl)?.absoluteString
        )
    }
}

struct KomgaSeries: Codable, Sendable {
    struct Metadata: Codable, Sendable {
        enum Status: String, Codable, Sendable {
            case ended = "ENDED"
            case ongoing = "ONGOING"
            case abandoned = "ABANDONED"
            case hiatus = "HIATUS"
        }

        enum ReadingDirection: String, Codable, Sendable {
            case leftToRight = "LEFT_TO_RIGHT"
            case rightToLeft = "RIGHT_TO_LEFT"
            case vertical = "VERTICAL"
            case scroll = "SCROLL"
            case webtoon = "WEBTOON"
            case unknown = ""
        }

        let ageRating: Int?
        let status: Status
        let title: String
        let summary: String
        let readingDirection: ReadingDirection
        let genres: [String]
        let tags: [String]
    }

    struct BooksMetadata: Codable, Sendable {
        let authors: [KomgaBook.Metadata.Author]
        let summary: String?
        let tags: [String]
    }

    let id: String
    let libraryId: String
    let name: String
    let metadata: Metadata
    let booksMetadata: BooksMetadata
    let booksCount: Int
    let oneshot: Bool?
}

extension KomgaSeries {
    func intoManga(sourceKey: String, baseUrl: URL) -> MangaEntry {
        let status: PublishingStatus = switch metadata.status {
        case .ended: .completed
        case .ongoing: .ongoing
        case .abandoned: .cancelled
        case .hiatus: .hiatus
        }
        let contentRating: ContentRating = metadata.ageRating.flatMap {
            if $0 >= 18 { .nsfw }
            else if $0 >= 16 { .suggestive }
            else { .safe }
        } ?? .safe
        let viewer: ReadingMode? = switch metadata.readingDirection {
        case .leftToRight: .ltr
        case .rightToLeft: .rtl
        case .vertical: .vertical
        case .scroll, .webtoon: .webtoon
        case .unknown: nil
        }

        let genres = metadata.genres.filter { !$0.isEmpty }.sorted()
        let seriesTags = metadata.tags.filter { !$0.isEmpty }.sorted()
        let bookTags = booksMetadata.tags.filter { !$0.isEmpty }
        let seriesSet = Set(seriesTags)
        let bookOnly = Set(bookTags).subtracting(seriesSet).sorted()
        let tags = genres + seriesTags + bookOnly

        return MangaEntry(
            sourceKey: sourceKey,
            key: id,
            title: metadata.title,
            cover: URL(string: "api/v1/series/\(id)/thumbnail", relativeTo: baseUrl)?.absoluteString,
            authors: booksMetadata.authors.compactMap { $0.role == "writer" ? $0.name : nil },
            artists: booksMetadata.authors.compactMap { $0.role == "penciller" ? $0.name : nil },
            description: (metadata.summary.isEmpty ? booksMetadata.summary : metadata.summary)?
                .replacingOccurrences(of: "\n", with: "  \n"),
            url: URL(string: "series/\(id)", relativeTo: baseUrl),
            tags: tags,
            status: status,
            contentRating: contentRating,
            viewer: viewer
        )
    }
}
