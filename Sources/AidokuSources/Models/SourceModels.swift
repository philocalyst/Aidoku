//
//  SourceModels.swift
//  AidokuSources
//
//  Platform-agnostic source content models (mirrors AidokuRunner surface without UIKit).
//  Domain types (IDs, ratings, status, reading mode, CustomSourceConfig) come from AidokuDomain.
//

import AidokuDomain
import Foundation

// MARK: - Source metadata

public enum LanguageSelectType: String, Codable, Sendable, Hashable {
    case single
    case multiple
}

public struct SourceConfig: Hashable, Codable, Sendable {
    public var languageSelectType: LanguageSelectType
    public var supportsTagSearch: Bool
    public var breakingChangeVersion: Int?

    public init(
        languageSelectType: LanguageSelectType = .multiple,
        supportsTagSearch: Bool = false,
        breakingChangeVersion: Int? = nil
    ) {
        self.languageSelectType = languageSelectType
        self.supportsTagSearch = supportsTagSearch
        self.breakingChangeVersion = breakingChangeVersion
    }
}

public struct SourceFeatures: Hashable, Codable, Sendable {
    public var providesListings: Bool
    public var providesHome: Bool
    public var dynamicFilters: Bool
    public var dynamicSettings: Bool
    public var dynamicListings: Bool
    public var processesPages: Bool
    public var providesImageRequests: Bool
    public var providesPageDescriptions: Bool
    public var providesAlternateCovers: Bool
    public var providesBaseUrl: Bool
    public var handlesNotifications: Bool
    public var handlesDeepLinks: Bool
    public var handlesBasicLogin: Bool
    public var handlesWebLogin: Bool

    public init(
        providesListings: Bool = false,
        providesHome: Bool = false,
        dynamicFilters: Bool = false,
        dynamicSettings: Bool = false,
        dynamicListings: Bool = false,
        processesPages: Bool = false,
        providesImageRequests: Bool = false,
        providesPageDescriptions: Bool = false,
        providesAlternateCovers: Bool = false,
        providesBaseUrl: Bool = false,
        handlesNotifications: Bool = false,
        handlesDeepLinks: Bool = false,
        handlesBasicLogin: Bool = false,
        handlesWebLogin: Bool = false
    ) {
        self.providesListings = providesListings
        self.providesHome = providesHome
        self.dynamicFilters = dynamicFilters
        self.dynamicSettings = dynamicSettings
        self.dynamicListings = dynamicListings
        self.processesPages = processesPages
        self.providesImageRequests = providesImageRequests
        self.providesPageDescriptions = providesPageDescriptions
        self.providesAlternateCovers = providesAlternateCovers
        self.providesBaseUrl = providesBaseUrl
        self.handlesNotifications = handlesNotifications
        self.handlesDeepLinks = handlesDeepLinks
        self.handlesBasicLogin = handlesBasicLogin
        self.handlesWebLogin = handlesWebLogin
    }
}

// MARK: - Kind of installed source package

public enum SourceKind: String, Codable, Sendable, Hashable {
    /// Modern interpreter source (AidokuRunner / Wasm interpreter).
    case modern
    /// Legacy wasm3 source (`main.wasm` + host ABI).
    case legacy
    /// Built-in custom source (local / komga / kavita / suwayomi).
    case custom
}

// MARK: - Content

/// Source catalog listing (distinct from Domain.Listing which only has name/flags).
public struct Listing: Hashable, Codable, Sendable, Identifiable {
    public enum Kind: String, Codable, Sendable {
        case `default`
        case home
    }

    public var id: String
    public var name: String
    public var kind: Kind

    public init(id: String, name: String, kind: Kind = .default) {
        self.id = id
        self.name = name
        self.kind = kind
    }
}

public struct MangaEntry: Hashable, Codable, Sendable, Identifiable {
    public var sourceKey: String
    public var key: String
    public var title: String
    public var cover: String?
    public var authors: [String]?
    public var artists: [String]?
    public var description: String?
    public var url: URL?
    public var tags: [String]
    public var status: PublishingStatus
    public var contentRating: ContentRating
    public var viewer: ReadingMode?
    public var chapters: [ChapterEntry]?

    public var id: MangaID {
        MangaID(sourceKey: sourceKey, mangaKey: key)
    }

    public init(
        sourceKey: String,
        key: String,
        title: String,
        cover: String? = nil,
        authors: [String]? = nil,
        artists: [String]? = nil,
        description: String? = nil,
        url: URL? = nil,
        tags: [String] = [],
        status: PublishingStatus = .unknown,
        contentRating: ContentRating = .safe,
        viewer: ReadingMode? = nil,
        chapters: [ChapterEntry]? = nil
    ) {
        self.sourceKey = sourceKey
        self.key = key
        self.title = title
        self.cover = cover
        self.authors = authors
        self.artists = artists
        self.description = description
        self.url = url
        self.tags = tags
        self.status = status
        self.contentRating = contentRating
        self.viewer = viewer
        self.chapters = chapters
    }

    public func copy(from other: MangaEntry) -> MangaEntry {
        var result = self
        result.title = other.title
        if other.cover != nil { result.cover = other.cover }
        if other.authors != nil { result.authors = other.authors }
        if other.artists != nil { result.artists = other.artists }
        if other.description != nil { result.description = other.description }
        if other.url != nil { result.url = other.url }
        if !other.tags.isEmpty { result.tags = other.tags }
        result.status = other.status
        result.contentRating = other.contentRating
        if other.viewer != nil { result.viewer = other.viewer }
        if other.chapters != nil { result.chapters = other.chapters }
        return result
    }
}

public struct ChapterEntry: Hashable, Codable, Sendable, Identifiable {
    public var key: String
    public var title: String?
    public var chapterNumber: Float?
    public var volumeNumber: Float?
    public var dateUploaded: Date?
    public var scanlators: [String]?
    public var url: URL?
    public var language: String?
    public var thumbnail: String?
    public var locked: Bool

    public var id: String { key }

    public init(
        key: String,
        title: String? = nil,
        chapterNumber: Float? = nil,
        volumeNumber: Float? = nil,
        dateUploaded: Date? = nil,
        scanlators: [String]? = nil,
        url: URL? = nil,
        language: String? = nil,
        thumbnail: String? = nil,
        locked: Bool = false
    ) {
        self.key = key
        self.title = title
        self.chapterNumber = chapterNumber
        self.volumeNumber = volumeNumber
        self.dateUploaded = dateUploaded
        self.scanlators = scanlators
        self.url = url
        self.language = language
        self.thumbnail = thumbnail
        self.locked = locked
    }
}

/// Source-runner page of manga entries (distinct from Domain `MangaPageResult` of `MangaDTO`s).
public struct SourceMangaPageResult: Hashable, Codable, Sendable {
    public var entries: [MangaEntry]
    public var hasNextPage: Bool

    public init(entries: [MangaEntry], hasNextPage: Bool) {
        self.entries = entries
        self.hasNextPage = hasNextPage
    }
}

/// Back-compat alias for call sites inside this package.
/// Named distinctly from Domain's `MangaPageResult` (which holds `[MangaDTO]`).
public typealias MangaPageResult = SourceMangaPageResult

/// Runner page payload (not Domain.PageContent).
public enum PageContent: Hashable, Codable, Sendable {
    case url(url: URL, context: PageContext? = nil)
    case text(String)
    case imageData(Data)
    case zipFile(url: URL, filePath: String)
}

/// Runner image-request context bag (not Domain's `PageContext` typealias).
public struct PageContext: Hashable, Codable, Sendable {
    public var values: [String: String]

    public init(values: [String: String] = [:]) {
        self.values = values
    }

    /// Convenience from a Domain-style string dictionary.
    public init(dictionary: [String: String]) {
        self.values = dictionary
    }
}

public struct Page: Hashable, Codable, Sendable {
    public var content: PageContent
    public var hasDescription: Bool
    public var description: String?

    public init(content: PageContent, hasDescription: Bool = false, description: String? = nil) {
        self.content = content
        self.hasDescription = hasDescription
        self.description = description
    }
}

public struct DeepLinkResult: Hashable, Codable, Sendable {
    public var mangaKey: String
    public var chapterKey: String?

    public init(mangaKey: String, chapterKey: String? = nil) {
        self.mangaKey = mangaKey
        self.chapterKey = chapterKey
    }
}

// MARK: - Errors

public enum SourceError: Error, Sendable, Equatable {
    case unimplemented
    case missingResult
    case networkError
    case message(String)
    case notLoggedIn
    case invalidKey
}

// MARK: - Image request

public struct ImageRequestInfo: Hashable, Sendable {
    public var url: URL
    public var method: HTTPMethod
    public var headers: [String: String]
    public var body: Data?

    public init(
        url: URL,
        method: HTTPMethod = .get,
        headers: [String: String] = [:],
        body: Data? = nil
    ) {
        self.url = url
        self.method = method
        self.headers = headers
        self.body = body
    }

    public func asURLRequest() -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method.rawValue
        for (key, value) in headers {
            request.setValue(value, forHTTPHeaderField: key)
        }
        request.httpBody = body
        return request
    }
}

// MARK: - Installed source descriptor (value type)

public struct SourceDescriptor: Hashable, Codable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var version: Int
    public var languages: [String]
    public var urls: [URL]
    public var contentRating: SourceContentRating
    public var kind: SourceKind
    public var url: URL?
    public var imageURL: URL?
    public var config: SourceConfig?
    /// Not Codable via synthesis — `CustomSourceConfig` uses a binary wire format.
    public var customConfig: CustomSourceConfig?
    public var features: SourceFeatures
    public var staticListings: [Listing]

    public var key: String { id }

    public init(
        id: String,
        name: String,
        version: Int = 1,
        languages: [String] = ["multi"],
        urls: [URL] = [],
        contentRating: SourceContentRating = .safe,
        kind: SourceKind = .modern,
        url: URL? = nil,
        imageURL: URL? = nil,
        config: SourceConfig? = nil,
        customConfig: CustomSourceConfig? = nil,
        features: SourceFeatures = .init(),
        staticListings: [Listing] = []
    ) {
        self.id = id
        self.name = name
        self.version = version
        self.languages = languages
        self.urls = urls
        self.contentRating = contentRating
        self.kind = kind
        self.url = url
        self.imageURL = imageURL
        self.config = config
        self.customConfig = customConfig
        self.features = features
        self.staticListings = staticListings
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case version
        case languages
        case urls
        case contentRating
        case kind
        case url
        case imageURL
        case config
        case customConfig
        case features
        case staticListings
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        version = try container.decode(Int.self, forKey: .version)
        languages = try container.decode([String].self, forKey: .languages)
        urls = try container.decode([URL].self, forKey: .urls)
        contentRating = try container.decode(SourceContentRating.self, forKey: .contentRating)
        kind = try container.decode(SourceKind.self, forKey: .kind)
        url = try container.decodeIfPresent(URL.self, forKey: .url)
        imageURL = try container.decodeIfPresent(URL.self, forKey: .imageURL)
        config = try container.decodeIfPresent(SourceConfig.self, forKey: .config)
        if let data = try container.decodeIfPresent(Data.self, forKey: .customConfig) {
            customConfig = try CustomSourceConfig(from: data)
        } else {
            customConfig = nil
        }
        features = try container.decode(SourceFeatures.self, forKey: .features)
        staticListings = try container.decode([Listing].self, forKey: .staticListings)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(version, forKey: .version)
        try container.encode(languages, forKey: .languages)
        try container.encode(urls, forKey: .urls)
        try container.encode(contentRating, forKey: .contentRating)
        try container.encode(kind, forKey: .kind)
        try container.encodeIfPresent(url, forKey: .url)
        try container.encodeIfPresent(imageURL, forKey: .imageURL)
        try container.encodeIfPresent(config, forKey: .config)
        if let customConfig {
            try container.encode(customConfig.encode(), forKey: .customConfig)
        }
        try container.encode(features, forKey: .features)
        try container.encode(staticListings, forKey: .staticListings)
    }
}
