//
//  NetHostImpl.swift
//  AidokuSources
//
//  Async-first network host. Replaces WasmNet semaphore pattern.
//

import AidokuDomain
import Foundation

public actor NetHostImpl: NetHost {
    private let client: any NetworkClient
    private var nextId: Int32 = 0
    private var requests: [Int32: HostHTTPRequest] = [:]

    private var rateLimit: Int = -1
    private var period: TimeInterval = 60
    private var lastRequestTime: Date?
    private var passedRequests: Int = 0
    private var defaultHeaders: [String: String]

    public init(
        client: any NetworkClient = URLSessionNetworkClient(),
        defaultHeaders: [String: String] = [:]
    ) {
        self.client = client
        self.defaultHeaders = defaultHeaders
    }

    public func createRequest() async -> Int32 {
        nextId += 1
        let id = nextId
        requests[id] = HostHTTPRequest(id: id, headers: defaultHeaders)
        return id
    }

    public func setURL(_ url: String, requestId: Int32) async {
        requests[requestId]?.url = url
    }

    public func setMethod(_ method: HTTPMethod, requestId: Int32) async {
        requests[requestId]?.method = method
    }

    public func setHeader(name: String, value: String, requestId: Int32) async {
        requests[requestId]?.headers[name] = value
    }

    public func setBody(_ body: Data, requestId: Int32) async {
        requests[requestId]?.body = body
    }

    public func getRequest(_ requestId: Int32) async -> HostHTTPRequest? {
        requests[requestId]
    }

    public func setRateLimit(_ limit: Int, periodSeconds: TimeInterval) async {
        rateLimit = limit
        period = periodSeconds
    }

    public func close(requestId: Int32) async {
        requests[requestId] = nil
    }

    public func send(requestId: Int32) async throws -> HostHTTPResponse {
        guard var request = requests[requestId] else {
            throw AidokuError.source("Unknown request id \(requestId)")
        }
        guard let urlString = request.url, let url = URL(string: urlString) else {
            throw AidokuError.invalidData("Missing or invalid URL for request \(requestId)")
        }

        try await waitForRateLimit()

        let method = request.method ?? .get
        let networkRequest = NetworkRequest(
            url: url,
            method: method,
            headers: request.headers,
            body: request.body
        )
        let response = try await client.data(for: networkRequest)
        // Persist final URL after redirects so subsequent getRequest/reads stay consistent.
        if let finalURL = response.url {
            request.url = finalURL.absoluteString
        }
        requests[requestId] = request

        return HostHTTPResponse(
            data: response.data,
            statusCode: response.statusCode,
            headers: response.headers
        )
    }

    private func waitForRateLimit() async throws {
        guard rateLimit > 0 else { return }
        let now = Date()
        if let last = lastRequestTime, now.timeIntervalSince(last) > period {
            passedRequests = 0
            lastRequestTime = now
        }
        if lastRequestTime == nil {
            lastRequestTime = now
        }
        if passedRequests >= rateLimit {
            let elapsed = now.timeIntervalSince(lastRequestTime ?? now)
            let remaining = period - elapsed
            if remaining > 0 {
                try await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000))
            }
            passedRequests = 0
            lastRequestTime = Date()
        }
        passedRequests += 1
    }
}
