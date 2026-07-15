//
//  KomgaApi.swift
//  AidokuTracking
//

import AidokuDomain
import Foundation

public actor KomgaApi {
    private let network: any NetworkSession
    private let auth: any ServerAuthProvider

    public init(
        network: any NetworkSession = URLSessionNetworkSession(),
        auth: any ServerAuthProvider
    ) {
        self.network = network
        self.auth = auth
    }

    public func shouldUseChapters(sourceKey: String, mangaKey: String) async -> Bool {
        let displayMode = await auth.chapterDisplayMode(sourceKey: sourceKey, mangaKey: mangaKey)
        switch displayMode {
        case .chapterNumber: return true
        case .volumeNumber: return false
        case .default: return await auth.useChapters(sourceKey: sourceKey)
        }
    }

    public func getState(sourceKey: String, seriesId: String) async throws -> TrackState? {
        guard let authorization = await auth.authorization(for: sourceKey) else {
            throw KomgaTrackerError.notLoggedIn
        }
        let base = try await auth.serverURL(for: sourceKey)
        guard let url = URL(string: "api/v2/series/\(seriesId)/read-progress/tachiyomi", relativeTo: base) else {
            throw ServerAuthError.invalidServerURL
        }
        var request = URLRequest(url: url)
        authorization.apply(to: &request)
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let data: KomgaReadProgress = try await network.object(from: request)
        let useChapters = await shouldUseChapters(sourceKey: sourceKey, mangaKey: seriesId)
        if useChapters {
            return .init(
                lastReadChapter: data.lastReadContinuousNumberSort,
                totalChapters: Int(floor(data.maxNumberSort))
            )
        } else {
            return .init(
                lastReadVolume: Int(floor(data.lastReadContinuousNumberSort)),
                totalVolumes: Int(floor(data.maxNumberSort))
            )
        }
    }

    public func update(sourceKey: String, seriesId: String, update: TrackUpdate) async throws {
        let useChapters = await shouldUseChapters(sourceKey: sourceKey, mangaKey: seriesId)
        guard let lastReadVolume = useChapters
            ? update.lastReadChapter.map({ Int(floor($0)) })
            : update.lastReadVolume
        else { return }

        guard let authorization = await auth.authorization(for: sourceKey) else {
            throw KomgaTrackerError.notLoggedIn
        }
        let base = try await auth.serverURL(for: sourceKey)
        guard let url = URL(string: "api/v2/series/\(seriesId)/read-progress/tachiyomi", relativeTo: base) else {
            throw ServerAuthError.invalidServerURL
        }
        var request = URLRequest(url: url)
        authorization.apply(to: &request)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpMethod = "PUT"
        request.httpBody = try? JSONEncoder().encode(KomgaReadProgressUpdate(lastBookNumberSortRead: Float(lastReadVolume)))
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        _ = try await network.data(for: request)
    }

    public func updateReadProgress(
        sourceKey: String,
        bookId: String,
        progress: ChapterReadProgress
    ) async throws {
        guard let authorization = await auth.authorization(for: sourceKey) else {
            throw KomgaTrackerError.notLoggedIn
        }
        let base = try await auth.serverURL(for: sourceKey)
        guard let bookUrl = URL(string: "api/v1/books/\(bookId)/", relativeTo: base),
              let url = URL(string: "read-progress", relativeTo: bookUrl)
        else { return }

        var request = URLRequest(url: url)
        authorization.apply(to: &request)
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        if !progress.completed && progress.page <= 0 {
            request.httpMethod = "DELETE"
        } else {
            request.httpMethod = "PATCH"
            let page: Int
            if progress.completed {
                let book: KomgaBookDTO = try await object(
                    path: "api/v1/books/\(bookId)",
                    sourceKey: sourceKey
                )
                page = book.media.pagesCount
            } else {
                page = progress.page
            }
            request.httpBody = try? JSONEncoder().encode(KomgaBookReadProgressUpdate(
                page: page,
                completed: progress.completed
            ))
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        _ = try await network.data(for: request)
    }

    public func getSeriesReadProgress(sourceKey: String, seriesId: String) async throws -> [String: ChapterReadProgress] {
        let response: KomgaPageResponseDTO<[KomgaBookDTO]> = try await object(
            path: "api/v1/series/\(seriesId)/books?unpaged=true",
            sourceKey: sourceKey
        )
        var progressMap: [String: ChapterReadProgress] = [:]
        for book in response.content {
            guard let readProgress = book.readProgress else { continue }
            progressMap[book.id] = .init(
                completed: readProgress.completed,
                page: readProgress.page,
                date: readProgress.lastModified
            )
        }
        return progressMap
    }

    private func object<T: Decodable>(path: String, sourceKey: String) async throws -> T {
        guard let authorization = await auth.authorization(for: sourceKey) else {
            throw KomgaTrackerError.notLoggedIn
        }
        let base = try await auth.serverURL(for: sourceKey)
        guard let url = URL(string: path, relativeTo: base) else {
            throw ServerAuthError.invalidServerURL
        }
        var request = URLRequest(url: url)
        authorization.apply(to: &request)
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let string = try container.decode(String.self)
            let formatter = DateFormatter()
            formatter.timeZone = TimeZone(secondsFromGMT: 0)
            formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss'Z'"
            if let date = formatter.date(from: string) { return date }
            formatter.dateFormat = "yyyy-MM-dd"
            return formatter.date(from: string) ?? .distantPast
        }
        return try await network.object(from: request, decoder: decoder)
    }
}

// MARK: - Models

struct KomgaReadProgress: Codable, Sendable {
    let booksCount: Int?
    let booksReadCount: Int?
    let booksUnreadCount: Int?
    let booksInProgressCount: Int?
    let lastReadContinuousNumberSort: Float
    let maxNumberSort: Float
}

struct KomgaReadProgressUpdate: Codable, Sendable {
    let lastBookNumberSortRead: Float
}

struct KomgaBookReadProgressUpdate: Codable, Sendable {
    let page: Int
    let completed: Bool
}

struct KomgaPageResponseDTO<T: Codable & Sendable>: Codable, Sendable {
    let content: T
    let totalPages: Int
}

struct KomgaBookDTO: Codable, Sendable {
    struct Media: Codable, Sendable {
        let pagesCount: Int
    }
    struct ReadProgress: Codable, Sendable {
        let page: Int
        let completed: Bool
        let lastModified: Date?
    }
    let id: String
    let media: Media
    let readProgress: ReadProgress?
}
