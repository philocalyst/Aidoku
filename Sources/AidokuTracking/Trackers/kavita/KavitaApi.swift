//
//  KavitaApi.swift
//  AidokuTracking
//

import Foundation

public actor KavitaApi {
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
        let volumes: [KavitaVolumeDTO] = try await request(
            path: "api/Series/volumes?seriesId=\(seriesId)",
            sourceKey: sourceKey
        )

        var totalVolumes = 0
        var totalChapters = 0
        for volume in volumes {
            if volume.number > 0 && volume.number < 100000 {
                totalVolumes = max(totalVolumes, volume.number)
            }
            let chapterMax = volume.chapters
                .compactMap { chapter -> Int? in
                    guard let number = Float(chapter.number) else { return nil }
                    if number > 0 && number < 100000 {
                        return Int(floor(number))
                    }
                    return nil
                }
                .max()
            if let chapterMax {
                totalChapters = max(totalChapters, chapterMax)
            }
        }

        let latestChapter: KavitaVolumeDTO.Chapter? = try? await request(
            path: "api/Tachiyomi/latest-chapter?seriesId=\(seriesId)",
            sourceKey: sourceKey
        )

        return .init(
            lastReadChapter: latestChapter.flatMap { chapter -> Float? in
                guard let number = Float(chapter.number) else { return nil }
                if number > 0 && number < 100000 { return number }
                return nil
            },
            totalChapters: totalChapters,
            totalVolumes: totalVolumes
        )
    }

    public func update(sourceKey: String, seriesId: String, update: TrackUpdate) async throws {
        guard let lastReadChapter = update.lastReadChapter else { return }
        let _: Bool = try await request(
            path: "api/Tachiyomi/mark-chapter-until-as-read?seriesId=\(seriesId)&chapterNumber=\(lastReadChapter)",
            sourceKey: sourceKey,
            method: "POST",
            body: Data("{}".utf8)
        )
    }

    public func updateReadProgress(
        sourceKey: String,
        seriesId: Int,
        chapterId: Int,
        progress: ChapterReadProgress
    ) async throws {
        struct Response: Decodable, Sendable {
            let libraryId: Int
            let volumeId: Int
            let pages: Int
        }
        let response: Response = try await request(
            path: "api/reader/chapter-info?chapterId=\(chapterId)",
            sourceKey: sourceKey
        )
        let pageNum = progress.completed ? response.pages + 1 : progress.page

        struct Payload: Encodable {
            let libraryId: Int
            let seriesId: Int
            let volumeId: Int
            let chapterId: Int
            let pageNum: Int
        }
        let payload = Payload(
            libraryId: response.libraryId,
            seriesId: seriesId,
            volumeId: response.volumeId,
            chapterId: chapterId,
            pageNum: pageNum - 1
        )
        let _: Bool? = try? await request(
            path: "api/reader/progress",
            sourceKey: sourceKey,
            method: "POST",
            body: JSONEncoder().encode(payload)
        )
    }

    public func getSeriesReadProgress(sourceKey: String, seriesId: String) async throws -> [String: ChapterReadProgress] {
        let volumes: [KavitaVolumeDTO] = try await request(
            path: "api/Series/volumes?seriesId=\(seriesId)",
            sourceKey: sourceKey
        )
        var progressMap: [String: ChapterReadProgress] = [:]
        for volume in volumes {
            for chapter in volume.chapters {
                let completed = chapter.pagesRead == chapter.pages
                let page = chapter.pagesRead
                if page == 0 && !completed { continue }
                progressMap["\(chapter.id)"] = .init(
                    completed: completed,
                    page: chapter.pagesRead + 1,
                    date: chapter.lastReadingProgressUtc
                )
            }
        }
        return progressMap
    }

    private func request<T: Decodable>(
        path: String,
        sourceKey: String,
        method: String = "GET",
        body: Data? = nil
    ) async throws -> T {
        guard let authorization = await auth.authorization(for: sourceKey) else {
            throw ServerAuthError.notLoggedIn
        }
        let base = try await auth.serverURL(for: sourceKey)
        guard let url = URL(string: path, relativeTo: base) else {
            throw ServerAuthError.invalidServerURL
        }
        var request = URLRequest(url: url)
        authorization.apply(to: &request)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpMethod = method
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let string = try container.decode(String.self)
            let formatter = DateFormatter()
            formatter.timeZone = TimeZone(secondsFromGMT: 0)
            formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSSS"
            if let date = formatter.date(from: string) { return date }
            formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
            return formatter.date(from: string) ?? .distantPast
        }
        return try await network.object(from: request, decoder: decoder)
    }
}

struct KavitaVolumeDTO: Codable, Sendable {
    struct Chapter: Codable, Sendable {
        let id: Int
        let number: String
        let title: String
        let titleName: String?
        let pages: Int
        let pagesRead: Int
        let lastReadingProgressUtc: Date
    }

    let id: Int
    let name: String
    let number: Int
    let seriesId: Int
    let chapters: [Chapter]
}
