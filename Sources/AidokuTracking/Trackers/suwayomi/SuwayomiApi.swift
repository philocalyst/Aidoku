//
//  SuwayomiApi.swift
//  AidokuTracking
//

import Foundation

public actor SuwayomiApi {
    private let network: any NetworkSession
    private let auth: any ServerAuthProvider

    public init(
        network: any NetworkSession = URLSessionNetworkSession(),
        auth: any ServerAuthProvider
    ) {
        self.network = network
        self.auth = auth
    }

    public func getState(sourceKey: String, seriesId: String) async throws -> TrackState? {
        guard let mangaId = Int(seriesId) else { throw SuwayomiTrackerError.invalidId }

        struct Payload: Encodable {
            let variables: Variables
            let query = """
                query GetTrackState($mangaId: Int!) {
                  manga(id: $mangaId) {
                    chapters { totalCount }
                    latestReadChapter { chapterNumber }
                    highestNumberedChapter { chapterNumber }
                  }
                }
                """
            struct Variables: Encodable { let mangaId: Int }
        }

        let response: SuwayomiTrackStateResponse = try await graphql(
            body: Payload(variables: .init(mangaId: mangaId)),
            sourceKey: sourceKey
        )
        return .init(
            lastReadChapter: response.data.manga.latestReadChapter?.chapterNumber,
            totalChapters: response.data.manga.highestNumberedChapter?.chapterNumber.flatMap { Int(floor($0)) }
                ?? response.data.manga.chapters.totalCount
        )
    }

    public func update(sourceKey: String, seriesId: String, update: TrackUpdate) async throws {
        guard let mangaId = Int(seriesId), let lastReadChapter = update.lastReadChapter else { return }

        struct GetChaptersPayload: Encodable {
            let variables: Variables
            let query = """
                query GetChaptersForTrackUpdate($mangaId: Int!) {
                  chapters(condition: {mangaId: $mangaId}) {
                    nodes { id chapterNumber }
                  }
                }
                """
            struct Variables: Encodable { let mangaId: Int }
        }

        let chapters: SuwayomiTrackChaptersResponse = try await graphql(
            body: GetChaptersPayload(variables: .init(mangaId: mangaId)),
            sourceKey: sourceKey
        )
        let ids = chapters.data.chapters.nodes
            .filter { floor($0.chapterNumber ?? 0) <= lastReadChapter }
            .map(\.id)
        guard !ids.isEmpty else { return }

        struct UpdatePayload: Encodable {
            let variables: Variables
            let query = """
                mutation MarkChaptersRead($ids: [Int!]!, $patch: UpdateChapterPatchInput!) {
                  updateChapters(input: {ids: $ids, patch: $patch}) {
                    chapters { id }
                  }
                }
                """
            struct Variables: Encodable {
                let ids: [Int]
                let patch: SuwayomiChapterProgressPatch
            }
        }

        let _: SuwayomiUpdateChaptersResponse = try await graphql(
            body: UpdatePayload(variables: .init(ids: ids, patch: .init(isRead: true))),
            sourceKey: sourceKey
        )
    }

    public func updateReadProgress(
        sourceKey: String,
        seriesId: Int,
        chapterId: Int,
        progress: ChapterReadProgress
    ) async throws {
        struct Payload: Encodable {
            let variables: Variables
            let query = """
                mutation UpdateChapterProgress($chapterId: Int!, $patch: UpdateChapterPatchInput!) {
                  updateChapter(input: {id: $chapterId, patch: $patch}) {
                    chapter { id }
                  }
                }
                """
            struct Variables: Encodable {
                let chapterId: Int
                let patch: SuwayomiChapterProgressPatch
            }
        }

        let lastPageRead = max(progress.page - 1, 0)
        let isMarkUnread = !progress.completed && lastPageRead == 0
        let patch = SuwayomiChapterProgressPatch(
            isRead: progress.completed,
            lastPageRead: isMarkUnread ? nil : lastPageRead
        )
        let _: SuwayomiUpdateChapterResponse = try await graphql(
            body: Payload(variables: .init(chapterId: chapterId, patch: patch)),
            sourceKey: sourceKey
        )
    }

    public func getSeriesReadProgress(sourceKey: String, seriesId: String) async throws -> [String: ChapterReadProgress] {
        guard let mangaId = Int(seriesId) else { throw SuwayomiTrackerError.invalidId }

        struct Payload: Encodable {
            let variables: Variables
            let query = """
                query GetSeriesReadProgress($mangaId: Int!) {
                  chapters(condition: {mangaId: $mangaId}) {
                    nodes { id isRead lastPageRead lastReadAt pageCount }
                  }
                }
                """
            struct Variables: Encodable { let mangaId: Int }
        }

        let response: SuwayomiReadProgressResponse = try await graphql(
            body: Payload(variables: .init(mangaId: mangaId)),
            sourceKey: sourceKey
        )

        var result: [String: ChapterReadProgress] = [:]
        for chapter in response.data.chapters.nodes {
            guard chapter.isRead || chapter.lastPageRead > 0 else { continue }
            result["\(chapter.id)"] = .init(
                completed: chapter.isRead,
                page: chapter.isRead
                    ? max(chapter.pageCount, chapter.lastPageRead + 1)
                    : chapter.lastPageRead + 1,
                date: Date(suwayomiTimestamp: chapter.lastReadAt)
            )
        }
        return result
    }

    private func graphql<T: Decodable, U: Encodable>(body: U, sourceKey: String) async throws -> T {
        let base = try await auth.serverURL(for: sourceKey)
        guard let url = URL(string: "api/graphql", relativeTo: base) else {
            throw ServerAuthError.invalidServerURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = try JSONEncoder().encode(body)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let authorization = await auth.authorization(for: sourceKey) {
            authorization.apply(to: &request)
        }
        let (data, _) = try await network.data(for: request)
        return try JSONDecoder().decode(T.self, from: data)
    }
}

// MARK: - Models

struct SuwayomiTrackStateResponse: Decodable, Sendable {
    let data: DataContainer
    struct DataContainer: Decodable, Sendable {
        let manga: Manga
    }
    struct Manga: Decodable, Sendable {
        let chapters: ChapterConnection
        let latestReadChapter: Chapter?
        let highestNumberedChapter: Chapter?
    }
    struct ChapterConnection: Decodable, Sendable {
        let totalCount: Int?
    }
    struct Chapter: Decodable, Sendable {
        let chapterNumber: Float?
    }
}

struct SuwayomiTrackChaptersResponse: Decodable, Sendable {
    let data: DataContainer
    struct DataContainer: Decodable, Sendable {
        let chapters: ChapterConnection
    }
    struct ChapterConnection: Decodable, Sendable {
        let nodes: [Chapter]
    }
    struct Chapter: Decodable, Sendable {
        let id: Int
        let chapterNumber: Float?
    }
}

struct SuwayomiReadProgressResponse: Decodable, Sendable {
    let data: DataContainer
    struct DataContainer: Decodable, Sendable {
        let chapters: ChapterConnection
    }
    struct ChapterConnection: Decodable, Sendable {
        let nodes: [Chapter]
    }
    struct Chapter: Decodable, Sendable {
        let id: Int
        let isRead: Bool
        let lastPageRead: Int
        let lastReadAt: String
        let pageCount: Int
    }
}

struct SuwayomiChapterProgressPatch: Encodable, Sendable {
    var isRead: Bool?
    var lastPageRead: Int?
}

struct SuwayomiUpdateChapterResponse: Decodable, Sendable {
    let data: DataContainer?
    struct DataContainer: Decodable, Sendable {
        let updateChapter: Payload?
    }
    struct Payload: Decodable, Sendable {
        let chapter: Chapter?
    }
    struct Chapter: Decodable, Sendable {
        let id: Int
    }
}

struct SuwayomiUpdateChaptersResponse: Decodable, Sendable {
    let data: DataContainer?
    struct DataContainer: Decodable, Sendable {
        let updateChapters: Payload?
    }
    struct Payload: Decodable, Sendable {
        let chapters: [Chapter]?
    }
    struct Chapter: Decodable, Sendable {
        let id: Int
    }
}

extension Date {
    init?(suwayomiTimestamp: String) {
        guard let value = Double(suwayomiTimestamp) else { return nil }
        self.init(timeIntervalSince1970: value > 10_000_000_000 ? value / 1000 : value)
    }
}
