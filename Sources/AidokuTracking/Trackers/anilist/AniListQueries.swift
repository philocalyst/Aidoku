//
//  AniListQueries.swift
//  AidokuTracking
//

import Foundation

enum AniListQueries {
    static let searchQuery = """
    query ($search: String) {
      Page(perPage: 20) {
        media(search: $search, type: MANGA, isAdult: false) {
          id
          title {
            userPreferred
          }
          description
          status
          format
          coverImage {
            medium
          }
          mediaListEntry {
            id
          }
        }
      }
    }
    """

    static let searchQueryNsfw = """
    query ($search: String) {
      Page(perPage: 20) {
        media(search: $search, type: MANGA) {
          id
          title {
            userPreferred
          }
          description
          status
          format
          coverImage {
            medium
          }
          mediaListEntry {
            id
          }
        }
      }
    }
    """

    static let mediaQuery = """
    query ($id: Int) {
      Media(id: $id) {
        id
        title {
          userPreferred
        }
        description
        status
        format
        coverImage {
          medium
        }
      }
    }
    """

    static let mediaStatusQuery = """
    query ($id: Int) {
      Media(id: $id) {
        chapters
        volumes
        mediaListEntry {
          status
          score(format: POINT_100)
          progress
          progressVolumes
          startedAt {
            year
            month
            day
          }
          completedAt {
            year
            month
            day
          }
        }
      }
    }
    """

    static let updateMediaQuery = """
    mutation (
     $id: Int,
     $status: MediaListStatus,
     $progress: Int,
     $volumes: Int,
     $score: Int,
     $startedAt: FuzzyDateInput,
     $completedAt: FuzzyDateInput
    ) {
     SaveMediaListEntry(
       mediaId: $id,
       status: $status,
       progress: $progress,
       progressVolumes: $volumes,
       scoreRaw: $score,
       startedAt: $startedAt,
       completedAt: $completedAt
     ) {
       id
     }
    }
    """

    static let viewerQuery = """
    query {
      Viewer {
        mediaListOptions {
          scoreFormat
        }
      }
    }
    """
}

// MARK: - GraphQL shared types

public struct GraphQLQuery: Codable, Sendable {
    public var query: String

    public init(query: String) {
        self.query = query
    }
}

public struct GraphQLVariableQuery<T: Codable>: Codable {
    public var query: String
    public var variables: T?

    public init(query: String, variables: T? = nil) {
        self.query = query
        self.variables = variables
    }
}

public struct GraphQLResponse<T: Codable & Sendable>: Codable, Sendable {
    public var data: T?
    public var errors: [GraphQLError]?

    public init(data: T? = nil, errors: [GraphQLError]? = nil) {
        self.data = data
        self.errors = errors
    }
}

public struct GraphQLError: Codable, Sendable {
    public var message: String?
    public var status: Int

    public init(message: String? = nil, status: Int) {
        self.message = message
        self.status = status
    }
}

public struct AniListSearchVars: Codable, Sendable {
    public var search: String

    public init(search: String) {
        self.search = search
    }
}

public struct AniListUpdateMediaVars: Codable, Sendable {
    public var id: Int
    public var status: String?
    public var progress: Int?
    public var volumes: Int?
    public var score: Int?
    public var startedAt: AniListDate?
    public var completedAt: AniListDate?

    public init(
        id: Int,
        status: String? = nil,
        progress: Int? = nil,
        volumes: Int? = nil,
        score: Int? = nil,
        startedAt: AniListDate? = nil,
        completedAt: AniListDate? = nil
    ) {
        self.id = id
        self.status = status
        self.progress = progress
        self.volumes = volumes
        self.score = score
        self.startedAt = startedAt
        self.completedAt = completedAt
    }
}

public struct AniListSearchResponse: Codable, Sendable {
    public var Page: ALPage?

    public init(Page: ALPage? = nil) {
        self.Page = Page
    }
}

public struct AniListMediaStatusVars: Codable, Sendable {
    public var id: Int

    public init(id: Int) {
        self.id = id
    }
}

public struct AniListMediaStatusResponse: Codable, Sendable {
    public var Media: Media?

    public init(Media: Media? = nil) {
        self.Media = Media
    }
}

public struct AniListUpdateResponse: Codable, Sendable {
    public var SaveMediaListEntry: SaveMediaListEntry

    public init(SaveMediaListEntry: SaveMediaListEntry) {
        self.SaveMediaListEntry = SaveMediaListEntry
    }
}

public struct AniListViewerResponse: Codable, Sendable {
    public var Viewer: User?

    public init(Viewer: User? = nil) {
        self.Viewer = Viewer
    }
}

public struct SaveMediaListEntry: Codable, Sendable {
    public var id: Int

    public init(id: Int) {
        self.id = id
    }
}

public struct ALPage: Codable, Sendable {
    public var media: [Media]

    public init(media: [Media]) {
        self.media = media
    }
}

public struct Media: Codable, Sendable {
    public var id: Int?
    public var title: MediaTitle?
    public var description: String?
    public var status: String?
    public var format: String?
    public var coverImage: MediaImage?
    public var mediaListEntry: MediaListEntry?
    public var chapters: Int?
    public var volumes: Int?

    public init(
        id: Int? = nil,
        title: MediaTitle? = nil,
        description: String? = nil,
        status: String? = nil,
        format: String? = nil,
        coverImage: MediaImage? = nil,
        mediaListEntry: MediaListEntry? = nil,
        chapters: Int? = nil,
        volumes: Int? = nil
    ) {
        self.id = id
        self.title = title
        self.description = description
        self.status = status
        self.format = format
        self.coverImage = coverImage
        self.mediaListEntry = mediaListEntry
        self.chapters = chapters
        self.volumes = volumes
    }
}

public struct MediaTitle: Codable, Sendable {
    public var userPreferred: String?

    public init(userPreferred: String? = nil) {
        self.userPreferred = userPreferred
    }
}

public struct MediaImage: Codable, Sendable {
    public var large: String?
    public var medium: String?

    public init(large: String? = nil, medium: String? = nil) {
        self.large = large
        self.medium = medium
    }
}

public struct MediaListEntry: Codable, Sendable {
    public var status: String?
    public var score: Float?
    public var progress: Int?
    public var progressVolumes: Int?
    public var startedAt: AniListDate?
    public var completedAt: AniListDate?

    public init(
        status: String? = nil,
        score: Float? = nil,
        progress: Int? = nil,
        progressVolumes: Int? = nil,
        startedAt: AniListDate? = nil,
        completedAt: AniListDate? = nil
    ) {
        self.status = status
        self.score = score
        self.progress = progress
        self.progressVolumes = progressVolumes
        self.startedAt = startedAt
        self.completedAt = completedAt
    }
}

public struct AniListDate: Codable, Sendable {
    public var year: Int?
    public var month: Int?
    public var day: Int?

    public init(year: Int? = nil, month: Int? = nil, day: Int? = nil) {
        self.year = year
        self.month = month
        self.day = day
    }
}

public struct User: Codable, Sendable {
    public var mediaListOptions: MediaListOptions?

    public init(mediaListOptions: MediaListOptions? = nil) {
        self.mediaListOptions = mediaListOptions
    }
}

public struct MediaListOptions: Codable, Sendable {
    public var scoreFormat: String?

    public init(scoreFormat: String? = nil) {
        self.scoreFormat = scoreFormat
    }
}
