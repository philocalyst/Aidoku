//
//  KomgaHelper.swift
//  AidokuSources
//

import Foundation

struct KomgaHelper: Sendable {
    let sourceKey: String
    let network: any NetworkClient
    let settings: any SettingsStore

    func getAuthorizationHeader() async -> String? {
        let username = await settings.getString("\(sourceKey).login.username")
        let password = await settings.getString("\(sourceKey).login.password")
        guard let username, let password else { return nil }
        let encoded = Data("\(username):\(password)".utf8).base64EncodedString()
        return "Basic \(encoded)"
    }

    func getConfiguredServer() async throws -> URL {
        guard let server = await settings.getString("\(sourceKey).server")?.urlWithTrailingSlash() else {
            throw SourceError.message("NO_SERVER_CONFIGURED")
        }
        return server
    }

    func getMirrors() async -> [URL] {
        await settings.getStringArray("\(sourceKey).mirrors")?
            .compactMap { $0.urlWithTrailingSlash() } ?? []
    }

    func request<T: Decodable>(
        path: String,
        method: HTTPMethod = .get,
        body: KomgaSearchBody? = nil,
        lastWorkingMirror: inout URL?
    ) async throws -> T {
        guard let auth = await getAuthorizationHeader() else {
            throw SourceError.message("NOT_LOGGED_IN")
        }

        let mainUrl = try await getConfiguredServer()
        let mirrors = await getMirrors()
        var allBaseUrls: [URL] = []
        if let lastWorkingMirror { allBaseUrls.append(lastWorkingMirror) }
        allBaseUrls.append(mainUrl)
        allBaseUrls.append(contentsOf: mirrors.filter { $0 != lastWorkingMirror })

        let timeout: TimeInterval? = mirrors.isEmpty ? nil : 5

        func doRequest(baseUrl: URL) async throws -> T {
            guard let url = URL(string: path, relativeTo: baseUrl) else {
                throw SourceError.message("INVALID_SERVER_URL")
            }
            var headers = [
                "Authorization": auth,
                "Accept": "application/json",
            ]
            var bodyData: Data?
            if let body {
                let encoder = JSONEncoder()
                encoder.dateEncodingStrategy = .iso8601
                bodyData = try? encoder.encode(body)
                headers["Content-Type"] = "application/json"
            }
            let response: NetworkResponse
            do {
                response = try await network.data(for: NetworkRequest(
                    url: url,
                    method: method,
                    headers: headers,
                    body: bodyData,
                    timeout: timeout
                ))
            } catch {
                throw SourceError.networkError
            }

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
            if let result = try? decoder.decode(T.self, from: response.data) {
                return result
            } else if let error = try? decoder.decode(KomgaError.self, from: response.data) {
                throw SourceError.message(error.error)
            } else {
                throw SourceError.message("UNKNOWN_ERROR")
            }
        }

        for (idx, baseUrl) in allBaseUrls.enumerated() {
            do {
                let result = try await doRequest(baseUrl: baseUrl)
                lastWorkingMirror = baseUrl == mainUrl ? nil : baseUrl
                return result
            } catch {
                if let err = error as? SourceError, err == .networkError, idx < allBaseUrls.count - 1 {
                    continue
                }
                if idx == allBaseUrls.count - 1 {
                    lastWorkingMirror = nil
                }
                throw error
            }
        }
        throw SourceError.networkError
    }

    struct Sort {
        var value: Int
        var ascending: Bool
    }

    func getConditions(filters: [FilterValue]) async throws -> (Sort, [KomgaSearchCondition]) {
        var conditions: [KomgaSearchCondition] = []
        var sort = Sort(value: 0, ascending: true)

        for filter in filters {
            switch filter {
            case let .text(id, value):
                let search = value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? value
                var authors: [KomgaBook.Metadata.Author] = []
                var mirror: URL?
                if id == "author" {
                    let result: KomgaPageResponse<[KomgaBook.Metadata.Author]> = try await request(
                        path: "api/v2/authors?search=\(search)&role=writer",
                        lastWorkingMirror: &mirror
                    )
                    authors.append(contentsOf: result.content)
                } else if id == "artist" {
                    let result: KomgaPageResponse<[KomgaBook.Metadata.Author]> = try await request(
                        path: "api/v2/authors?search=\(search)&role=penciller",
                        lastWorkingMirror: &mirror
                    )
                    authors.append(contentsOf: result.content)
                }
                if !authors.isEmpty {
                    conditions.append(.anyOf(authors.map {
                        .author(name: $0.name, role: $0.role, exclude: false)
                    }))
                }

            case let .sort(value):
                sort.value = value.index
                sort.ascending = value.ascending

            case let .multiselect(filterId, included, excluded):
                if filterId == "status" {
                    let mapped = included.compactMap { KomgaSeries.Metadata.Status(rawValue: $0) }
                    let excludedMapped = excluded.compactMap { KomgaSeries.Metadata.Status(rawValue: $0) }
                    if !mapped.isEmpty {
                        conditions.append(.anyOf(mapped.map { .seriesStatus($0) }))
                    }
                    for status in excludedMapped {
                        conditions.append(.seriesStatus(status, exclude: true))
                    }
                } else if filterId == "library" {
                    let includedConditions = included.map { KomgaSearchCondition.libraryId($0) }
                    let excludedConditions = excluded.map { KomgaSearchCondition.libraryId($0, exclude: true) }
                    if excluded.isEmpty && !included.isEmpty {
                        conditions.append(.anyOf(includedConditions))
                    } else if !included.isEmpty || !excluded.isEmpty {
                        conditions.append(.allOf(includedConditions + excludedConditions))
                    }
                } else if filterId == "genre" || filterId == "tag" {
                    let includedConditions: [KomgaSearchCondition] = included.map {
                        filterId == "genre" ? .genre($0) : .tag($0)
                    }
                    let excludedConditions: [KomgaSearchCondition] = excluded.map {
                        filterId == "genre" ? .genre($0, exclude: true) : .tag($0, exclude: true)
                    }
                    if excluded.isEmpty && !included.isEmpty {
                        conditions.append(.anyOf(includedConditions))
                    } else if !included.isEmpty || !excluded.isEmpty {
                        conditions.append(.allOf(includedConditions + excludedConditions))
                    }
                }

            default:
                continue
            }
        }
        return (sort, conditions)
    }
}
