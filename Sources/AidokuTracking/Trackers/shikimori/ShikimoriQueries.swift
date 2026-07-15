//
//  ShikimoriQueries.swift
//  AidokuTracking
//

import Foundation

public enum ShikimoriQueries {
    public static let searchQuery = """
    query($search: String, $censored: Boolean) {
      mangas(search: $search, limit: 25, censored: $censored) {
        id
        name
        russian
        status
        kind
        poster {
          mini2xUrl
        }
      }
    }
    """
}

public struct ShikimoriSearchVars: Codable, Sendable {
    public var search: String
    public var censored: Bool

    public init(search: String, censored: Bool) {
        self.search = search
        self.censored = censored
    }
}

public struct ShikimoriUser: Codable, Sendable {
    public var userId: Int

    public init(userId: Int) {
        self.userId = userId
    }

    public enum CodingKeys: String, CodingKey {
        case userId = "id"
    }
}

public struct ShikimoriPoster: Codable, Sendable {
    public var mini2xUrl: String

    public init(mini2xUrl: String) {
        self.mini2xUrl = mini2xUrl
    }
}

public struct ShikimoriMangas: Codable, Sendable {
    public var mangas: [ShikimoriManga]

    public init(mangas: [ShikimoriManga]) {
        self.mangas = mangas
    }
}

public struct ShikimoriManga: Codable, Sendable {
    public var id: String
    public var name: String
    public var russian: String?
    public var status: String
    public var kind: String
    public var poster: ShikimoriPoster

    public init(
        id: String,
        name: String,
        russian: String? = nil,
        status: String,
        kind: String,
        poster: ShikimoriPoster
    ) {
        self.id = id
        self.name = name
        self.russian = russian
        self.status = status
        self.kind = kind
        self.poster = poster
    }
}

public struct ShikimoriUserRate: Codable, Sendable {
    public var id: Int
    public var targetId: Int
    public var targetType: String
    public var status: String
    public var chapters: Int
    public var volumes: Int
    public var score: Int
    public var createdAt: String
    public var updatedAt: String

    public init(
        id: Int,
        targetId: Int,
        targetType: String,
        status: String,
        chapters: Int,
        volumes: Int,
        score: Int,
        createdAt: String,
        updatedAt: String
    ) {
        self.id = id
        self.targetId = targetId
        self.targetType = targetType
        self.status = status
        self.chapters = chapters
        self.volumes = volumes
        self.score = score
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public enum CodingKeys: String, CodingKey {
        case id, status, chapters, volumes, score
        case targetId = "target_id"
        case targetType = "target_type"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }
}
