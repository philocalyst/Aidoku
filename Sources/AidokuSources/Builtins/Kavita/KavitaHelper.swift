//
//  KavitaHelper.swift
//  AidokuSources
//

import Foundation

struct KavitaHelper: Sendable {
    let sourceKey: String
    let network: any NetworkClient
    let settings: any SettingsStore

    func authorize(headers: inout [String: String]) async -> Bool {
        if let token = await settings.getString("\(sourceKey).token") {
            headers["Authorization"] = "Bearer \(token)"
            return true
        } else if let cookie = await settings.getString("\(sourceKey).cookie") {
            headers["Cookie"] = cookie
            return true
        }
        return false
    }

    func getApiKey() async -> String {
        await settings.getString("\(sourceKey).apiKey") ?? ""
    }

    func getConfiguredServer() async throws -> URL {
        guard let server = await settings.getString("\(sourceKey).server")?.urlWithTrailingSlash() else {
            throw SourceError.message("NO_SERVER_CONFIGURED")
        }
        return server
    }

    func getMirrors() async -> [URL] {
        await settings.getStringArray("\(sourceKey).mirrors")?.compactMap(URL.init) ?? []
    }

    func request<T: Decodable>(
        path: String,
        method: HTTPMethod = .get,
        body: Data? = nil,
        lastWorkingMirror: inout URL?
    ) async throws -> T {
        let mainUrl = try await getConfiguredServer()
        let mirrors = await getMirrors()
        var allBaseUrls: [URL] = []
        if let lastWorkingMirror { allBaseUrls.append(lastWorkingMirror) }
        allBaseUrls.append(mainUrl)
        allBaseUrls.append(contentsOf: mirrors.filter { $0 != lastWorkingMirror })

        let timeout: TimeInterval? = mirrors.isEmpty ? nil : 5

        func doRequest(baseUrl: URL) async throws -> T? {
            guard let url = URL(string: path, relativeTo: baseUrl) else {
                throw SourceError.message("INVALID_SERVER_URL")
            }
            var headers = ["Accept": "application/json"]
            guard await authorize(headers: &headers) else {
                throw SourceError.message("NOT_LOGGED_IN")
            }
            if body != nil {
                headers["Content-Type"] = "application/json"
            }
            let response: NetworkResponse
            do {
                response = try await network.data(for: NetworkRequest(
                    url: url,
                    method: method,
                    headers: headers,
                    body: body,
                    timeout: timeout
                ))
            } catch {
                throw SourceError.networkError
            }
            if response.statusCode == 401 { return nil }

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
            if let result = try? decoder.decode(T.self, from: response.data) {
                return result
            } else if let error = try? decoder.decode(KavitaErrorResponse.self, from: response.data) {
                throw SourceError.message(error.title)
            } else {
                throw SourceError.message("UNKNOWN_ERROR")
            }
        }

        for (idx, baseUrl) in allBaseUrls.enumerated() {
            do {
                if let result = try await doRequest(baseUrl: baseUrl) {
                    lastWorkingMirror = baseUrl == mainUrl ? nil : baseUrl
                    return result
                }
            } catch {
                if let err = error as? SourceError, err == .networkError, idx < allBaseUrls.count - 1 {
                    continue
                }
                throw error
            }
        }
        lastWorkingMirror = nil
        throw SourceError.message("NOT_LOGGED_IN")
    }

    func getSearchFilter(query: String?, filters: [FilterValue]) -> KavitaFilterV2 {
        var statements: [KavitaFilterV2.Statement] = []
        var sortOptions: KavitaFilterV2.SortOptions?

        if let query, !query.isEmpty {
            statements.append(.init(comparison: .contains, field: .seriesName, value: query))
        }

        for filter in filters {
            switch filter {
            case let .text(id, value):
                if id == "author" {
                    statements.append(.init(comparison: .contains, field: .seriesName, value: value))
                }
            case let .sort(value):
                let field = KavitaSortField(rawValue: value.index + 1) ?? .sortName
                sortOptions = .init(sortField: field, isAscending: value.ascending)
            case let .multiselect(filterId, included, excluded):
                if let fieldId = Int(filterId), let field = KavitaFilterField(rawValue: fieldId) {
                    for id in included {
                        statements.append(.init(comparison: .equal, field: field, value: id))
                    }
                    for id in excluded {
                        statements.append(.init(comparison: .notEqual, field: field, value: id))
                    }
                }
            default:
                break
            }
        }

        return KavitaFilterV2(statements: statements, sortOptions: sortOptions)
    }
}
