//
//  MyAnimeListModels.swift
//  AidokuTracking
//

import Foundation

public struct MyAnimeListSearchResponse: Codable, Sendable {
    public var data: [MyAnimeListMangaNode]

    public init(data: [MyAnimeListMangaNode]) {
        self.data = data
    }
}

public struct MyAnimeListMangaNode: Codable, Sendable {
    public var node: MyAnimeListManga

    public init(node: MyAnimeListManga) {
        self.node = node
    }
}

public struct MyAnimeListMangaPicture: Codable, Sendable {
    public var medium: String?
    public var large: String?

    public init(medium: String? = nil, large: String? = nil) {
        self.medium = medium
        self.large = large
    }
}

public struct MyAnimeListMangaStatus: Codable, Sendable {
    public var isRereading: Bool?
    public var numVolumesRead: Int?
    public var numChaptersRead: Int?
    public var startDate: String?
    public var finishDate: String?
    public var updatedAt: String?
    public var status: String?
    public var score: Int?
    public var comments: String?

    public init(
        isRereading: Bool? = nil,
        numVolumesRead: Int? = nil,
        numChaptersRead: Int? = nil,
        startDate: String? = nil,
        finishDate: String? = nil,
        updatedAt: String? = nil,
        status: String? = nil,
        score: Int? = nil,
        comments: String? = nil
    ) {
        self.isRereading = isRereading
        self.numVolumesRead = numVolumesRead
        self.numChaptersRead = numChaptersRead
        self.startDate = startDate
        self.finishDate = finishDate
        self.updatedAt = updatedAt
        self.status = status
        self.score = score
        self.comments = comments
    }

    public enum CodingKeys: String, CodingKey {
        case isRereading = "is_rereading"
        case numVolumesRead = "num_volumes_read"
        case numChaptersRead = "num_chapters_read"
        case startDate = "start_date"
        case finishDate = "finish_date"
        case updatedAt = "updated_at"
        case status
        case score
        case comments
    }

    public func percentEncoded() -> Data? {
        var params: [String] = []
        if let isRereading { params.append("is_rereading=\(isRereading)") }
        if let numVolumesRead { params.append("num_volumes_read=\(numVolumesRead)") }
        if let numChaptersRead { params.append("num_chapters_read=\(numChaptersRead)") }
        if let startDate {
            if startDate == "1969-12-31" || startDate == "1970-01-01" {
                params.append("start_date=")
            } else {
                params.append("start_date=\(startDate)")
            }
        }
        if let finishDate {
            if finishDate == "1969-12-31" || finishDate == "1970-01-01" {
                params.append("finish_date=")
            } else {
                params.append("finish_date=\(finishDate)")
            }
        }
        if let status { params.append("status=\(status)") }
        if let score { params.append("score=\(score)") }
        if let comments { params.append("comments=\(comments)") }
        return params.joined(separator: "&").data(using: .utf8)
    }
}

public struct MyAnimeListManga: Codable, Sendable {
    public var id: Int
    public var title: String?
    public var synopsis: String?
    public var mainPicture: MyAnimeListMangaPicture?
    public var numVolumes: Int?
    public var numChapters: Int?
    public var status: String?
    public var mediaType: String?
    public var startDate: String?
    public var myListStatus: MyAnimeListMangaStatus?

    public init(
        id: Int,
        title: String? = nil,
        synopsis: String? = nil,
        mainPicture: MyAnimeListMangaPicture? = nil,
        numVolumes: Int? = nil,
        numChapters: Int? = nil,
        status: String? = nil,
        mediaType: String? = nil,
        startDate: String? = nil,
        myListStatus: MyAnimeListMangaStatus? = nil
    ) {
        self.id = id
        self.title = title
        self.synopsis = synopsis
        self.mainPicture = mainPicture
        self.numVolumes = numVolumes
        self.numChapters = numChapters
        self.status = status
        self.mediaType = mediaType
        self.startDate = startDate
        self.myListStatus = myListStatus
    }

    public enum CodingKeys: String, CodingKey {
        case id
        case title
        case synopsis
        case mainPicture = "main_picture"
        case numVolumes = "num_volumes"
        case numChapters = "num_chapters"
        case status
        case mediaType = "media_type"
        case startDate = "start_date"
        case myListStatus = "my_list_status"
    }
}
