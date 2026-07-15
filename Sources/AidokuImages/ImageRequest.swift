//
//  ImageRequest.swift
//  AidokuImages
//

import Foundation

/// Relative scheduling priority for image loads.
public enum ImagePriority: Int, Sendable, Hashable, Comparable {
    case veryLow = 0
    case low = 1
    case normal = 2
    case high = 3
    case veryHigh = 4

    public static func < (lhs: ImagePriority, rhs: ImagePriority) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

/// Cross-platform image load request (Nuke-inspired, no Nuke types).
public struct ImageRequest: Sendable {
    public enum Source: Sendable, Hashable {
        case url(URL)
        case data(Data)
        case file(URL)

        public var url: URL? {
            switch self {
            case .url(let url), .file(let url):
                return url
            case .data:
                return nil
            }
        }
    }

    public var source: Source
    /// Optional full URLRequest (headers, method). When set, network loads prefer this.
    public var urlRequest: URLRequest?
    public var processors: [any ImageProcessor]
    public var priority: ImagePriority
    /// When true, raw response bytes may be invalid images (page interceptor path).
    public var skipDecodeUntilProcessed: Bool
    /// Opaque user-info bag for interceptors / callers.
    public var userInfo: [String: String]
    public var options: Options

    public struct Options: Sendable, Hashable {
        /// Store original response bytes in disk cache.
        public var storeOriginalData: Bool
        /// Store processed image in memory cache.
        public var storeInMemoryCache: Bool
        /// Read from memory cache.
        public var readFromMemoryCache: Bool
        /// Read from disk cache.
        public var readFromDiskCache: Bool

        public init(
            storeOriginalData: Bool = true,
            storeInMemoryCache: Bool = true,
            readFromMemoryCache: Bool = true,
            readFromDiskCache: Bool = true
        ) {
            self.storeOriginalData = storeOriginalData
            self.storeInMemoryCache = storeInMemoryCache
            self.readFromMemoryCache = readFromMemoryCache
            self.readFromDiskCache = readFromDiskCache
        }

        public static let `default` = Options()
    }

    public init(
        url: URL,
        processors: [any ImageProcessor] = [],
        priority: ImagePriority = .normal,
        skipDecodeUntilProcessed: Bool = false,
        userInfo: [String: String] = [:],
        options: Options = .default
    ) {
        self.source = .url(url)
        self.urlRequest = nil
        self.processors = processors
        self.priority = priority
        self.skipDecodeUntilProcessed = skipDecodeUntilProcessed
        self.userInfo = userInfo
        self.options = options
    }

    public init(
        urlRequest: URLRequest,
        processors: [any ImageProcessor] = [],
        priority: ImagePriority = .normal,
        skipDecodeUntilProcessed: Bool = false,
        userInfo: [String: String] = [:],
        options: Options = .default
    ) {
        if let url = urlRequest.url {
            self.source = .url(url)
        } else {
            self.source = .data(Data())
        }
        self.urlRequest = urlRequest
        self.processors = processors
        self.priority = priority
        self.skipDecodeUntilProcessed = skipDecodeUntilProcessed
        self.userInfo = userInfo
        self.options = options
    }

    public init(
        data: Data,
        processors: [any ImageProcessor] = [],
        priority: ImagePriority = .normal,
        skipDecodeUntilProcessed: Bool = false,
        userInfo: [String: String] = [:],
        options: Options = .default
    ) {
        self.source = .data(data)
        self.urlRequest = nil
        self.processors = processors
        self.priority = priority
        self.skipDecodeUntilProcessed = skipDecodeUntilProcessed
        self.userInfo = userInfo
        self.options = options
    }

    public init(
        fileURL: URL,
        processors: [any ImageProcessor] = [],
        priority: ImagePriority = .normal,
        skipDecodeUntilProcessed: Bool = false,
        userInfo: [String: String] = [:],
        options: Options = .default
    ) {
        self.source = .file(fileURL)
        self.urlRequest = nil
        self.processors = processors
        self.priority = priority
        self.skipDecodeUntilProcessed = skipDecodeUntilProcessed
        self.userInfo = userInfo
        self.options = options
    }

    /// Stable cache key: source identity + processor identifiers.
    public var cacheKey: String {
        var parts: [String] = []
        switch source {
        case .url(let url):
            parts.append("url:\(url.absoluteString)")
        case .file(let url):
            parts.append("file:\(url.absoluteString)")
        case .data(let data):
            // Content hash so identical payloads coalesce.
            parts.append("data:\(stableHash(data))")
        }
        if let urlRequest {
            if let method = urlRequest.httpMethod {
                parts.append("m:\(method)")
            }
            if let headers = urlRequest.allHTTPHeaderFields, !headers.isEmpty {
                let sorted = headers.keys.sorted().map { "\($0)=\(headers[$0] ?? "")" }
                parts.append("h:\(sorted.joined(separator: "&"))")
            }
        }
        if !processors.isEmpty {
            parts.append("p:\(processors.map(\.identifier).joined(separator: "|"))")
        }
        if skipDecodeUntilProcessed {
            parts.append("skipDecode")
        }
        return parts.joined(separator: ";")
    }

    /// Disk cache key for *original* bytes (processors excluded).
    public var originalDataCacheKey: String {
        switch source {
        case .url(let url):
            return "url:\(url.absoluteString)"
        case .file(let url):
            return "file:\(url.absoluteString)"
        case .data(let data):
            return "data:\(stableHash(data))"
        }
    }
}

extension ImageRequest: Hashable {
    public static func == (lhs: ImageRequest, rhs: ImageRequest) -> Bool {
        lhs.cacheKey == rhs.cacheKey && lhs.priority == rhs.priority
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(cacheKey)
        hasher.combine(priority)
    }
}

private func stableHash(_ data: Data) -> String {
    // FNV-1a 64-bit — good enough for cache keys without CryptoDependency.
    var hash: UInt64 = 0xcbf29ce484222325
    for byte in data {
        hash ^= UInt64(byte)
        hash &*= 0x100000001b3
    }
    return String(hash, radix: 16)
}
