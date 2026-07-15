//
//  MangaBakaModels.swift
//  AidokuTracking
//

import AidokuDomain
import Foundation

public struct MangaBakaResponse<T: Decodable & Sendable>: Decodable, Sendable {
    public let status: Int
    public let message: String?
    public let data: T?
    public let issues: [MangaBakaIssue]?

    public init(status: Int, message: String? = nil, data: T? = nil, issues: [MangaBakaIssue]? = nil) {
        self.status = status
        self.message = message
        self.data = data
        self.issues = issues
    }
}

public struct MangaBakaIssue: Decodable, Sendable {
    public let code: String
    public let message: String?

    public init(code: String, message: String? = nil) {
        self.code = code
        self.message = message
    }
}

public enum MangaBakaStatus: String, Decodable, Sendable {
    case cancelled, completed, hiatus, releasing, unknown, upcoming

    public func into() -> PublishingStatus {
        switch self {
        case .cancelled: .cancelled
        case .completed: .completed
        case .hiatus: .hiatus
        case .releasing: .ongoing
        case .unknown: .unknown
        case .upcoming: .notPublished
        }
    }
}

public enum MangaBakaType: String, Decodable, Sendable {
    case manga, novel, manhwa, manhua, oel, other

    public func into() -> MediaType {
        switch self {
        case .manga: .manga
        case .novel: .novel
        case .manhwa: .manhwa
        case .manhua: .manhua
        case .oel: .oel
        case .other: .unknown
        }
    }
}

public struct MangaBakaSeries: Decodable, Sendable {
    public let id: Int
    public let title: String
    public let cover: Cover
    public let description: String?
    public let status: MangaBakaStatus
    public let type: MangaBakaType
    public let totalChapters: String?
    public let finalVolume: String?

    public init(
        id: Int,
        title: String,
        cover: Cover,
        description: String? = nil,
        status: MangaBakaStatus,
        type: MangaBakaType,
        totalChapters: String? = nil,
        finalVolume: String? = nil
    ) {
        self.id = id
        self.title = title
        self.cover = cover
        self.description = description
        self.status = status
        self.type = type
        self.totalChapters = totalChapters
        self.finalVolume = finalVolume
    }

    public struct Cover: Decodable, Sendable {
        public struct Raw: Decodable, Sendable {
            public let url: String?

            public init(url: String? = nil) {
                self.url = url
            }
        }

        public let raw: Raw

        public init(raw: Raw) {
            self.raw = raw
        }
    }

    public enum CodingKeys: String, CodingKey {
        case id, title, cover, description, status, type
        case totalChapters = "total_chapters"
        case finalVolume = "final_volume"
    }
}

public enum MangaBakaLibraryState: String, Codable, Sendable {
    case considering
    case planToRead = "plan_to_read"
    case reading
    case completed
    case rereading
    case paused
    case dropped

    public init(_ status: TrackStatus) {
        if status == .planning { self = .planToRead }
        else if status == .reading { self = .reading }
        else if status == .completed { self = .completed }
        else if status == .rereading { self = .rereading }
        else if status == .paused { self = .paused }
        else if status == .dropped { self = .dropped }
        else { self = .reading }
    }

    public func into() -> TrackStatus {
        switch self {
        case .considering, .planToRead: .planning
        case .reading: .reading
        case .completed: .completed
        case .rereading: .rereading
        case .paused: .paused
        case .dropped: .dropped
        }
    }
}

public struct MangaBakaLibraryEntry: Codable, Sendable {
    public var id: Int?
    public var seriesId: Int?
    public var state: MangaBakaLibraryState?
    public var rating: Int?
    public var progressChapter: Int?
    public var progressVolume: Int?
    public var startDate: String?
    public var finishDate: String?

    public init(
        id: Int? = nil,
        seriesId: Int? = nil,
        state: MangaBakaLibraryState? = nil,
        rating: Int? = nil,
        progressChapter: Int? = nil,
        progressVolume: Int? = nil,
        startDate: String? = nil,
        finishDate: String? = nil
    ) {
        self.id = id
        self.seriesId = seriesId
        self.state = state
        self.rating = rating
        self.progressChapter = progressChapter
        self.progressVolume = progressVolume
        self.startDate = startDate
        self.finishDate = finishDate
    }

    public enum CodingKeys: String, CodingKey {
        case id
        case seriesId = "series_id"
        case state, rating
        case progressChapter = "progress_chapter"
        case progressVolume = "progress_volume"
        case startDate = "start_date"
        case finishDate = "finish_date"
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(id, forKey: .id)
        try container.encodeIfPresent(seriesId, forKey: .seriesId)
        try container.encodeIfPresent(state, forKey: .state)
        try container.encodeIfPresent(rating, forKey: .rating)
        try container.encodeIfPresent(progressChapter, forKey: .progressChapter)
        try container.encodeIfPresent(progressVolume, forKey: .progressVolume)
        if let startDate {
            if startDate.hasPrefix("1969-12-31") || startDate.hasPrefix("1970-01-01") {
                try container.encodeNil(forKey: .startDate)
            } else {
                try container.encode(startDate, forKey: .startDate)
            }
        }
        if let finishDate {
            if finishDate.hasPrefix("1969-12-31") || finishDate.hasPrefix("1970-01-01") {
                try container.encodeNil(forKey: .finishDate)
            } else {
                try container.encode(finishDate, forKey: .finishDate)
            }
        }
    }
}

public enum MangaBakaApiError: Error, Sendable {
    case invalidURL
    case apiError(message: String)
}
