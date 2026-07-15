//
//  ImageLoader.swift
//  AidokuImages
//
//  Actor-owned pipeline: memory + disk cache, inflight coalescing, async decode.
//

import Foundation

/// Shared image pipeline (Nuke `ImagePipeline` replacement).
public actor ImageLoader {
    public static let shared = ImageLoader()

    public let memoryCache: MemoryCache
    public let diskCache: DiskCache?
    public let dataLoader: any ImageDataLoading

    private struct InflightEntry {
        let id: UUID
        let task: Task<ImageData, Error>
    }

    private var inflight: [String: InflightEntry] = [:]

    public init(
        memoryCache: MemoryCache = MemoryCache(
            costLimit: 100 * 1024 * 1024,
            countLimit: 1_000
        ),
        diskCache: DiskCache? = try? DiskCache(
            name: "app.aidoku.AidokuImages.datacache",
            sizeLimit: 500 * 1024 * 1024
        ),
        dataLoader: any ImageDataLoading = URLSessionImageDataLoader()
    ) {
        self.memoryCache = memoryCache
        self.diskCache = diskCache
        self.dataLoader = dataLoader
    }

    // MARK: - Public API

    /// Load, decode, and process an image for `request`.
    public func image(for request: ImageRequest) async throws -> ImageData {
        let key = request.cacheKey

        if request.options.readFromMemoryCache, let cached = memoryCache.value(forKey: key) {
            return cached
        }

        if let existing = inflight[key] {
            return try await awaitInflight(existing.task, request: request, key: key)
        }

        let id = UUID()
        let task = Task<ImageData, Error> {
            try await self.performLoad(request)
        }
        inflight[key] = InflightEntry(id: id, task: task)

        // Clear inflight when the *load* finishes, not when a waiter is cancelled.
        Task {
            _ = await task.result
            await self.clearInflight(key, id: id)
        }

        return try await awaitInflight(task, request: request, key: key)
    }

    private func awaitInflight(
        _ task: Task<ImageData, Error>,
        request: ImageRequest,
        key: String
    ) async throws -> ImageData {
        do {
            let image = try await task.value
            if request.options.storeInMemoryCache {
                memoryCache.setValue(image, forKey: key)
            }
            return image
        } catch is CancellationError {
            throw ImageError.cancelled
        } catch let error as ImageError {
            throw error
        } catch {
            throw ImageError.network(String(describing: error))
        }
    }

    private func clearInflight(_ key: String, id: UUID) {
        guard inflight[key]?.id == id else { return }
        inflight[key] = nil
    }

    /// Prefetch without returning (best-effort).
    public func prefetch(_ request: ImageRequest) {
        Task { _ = try? await image(for: request) }
    }

    public func cachedImage(for request: ImageRequest) -> ImageData? {
        memoryCache.value(forKey: request.cacheKey)
    }

    public func removeCachedImage(for request: ImageRequest) {
        memoryCache.removeValue(forKey: request.cacheKey)
    }

    public func clearMemoryCache() {
        memoryCache.removeAll()
    }

    public func clearDiskCache() async {
        try? diskCache?.removeAll()
    }

    public func clearAll() async {
        clearMemoryCache()
        await clearDiskCache()
    }

    /// Number of in-flight coalesced loads (for tests).
    public var inflightCount: Int {
        inflight.count
    }

    // MARK: - Pipeline

    private func performLoad(_ request: ImageRequest) async throws -> ImageData {
        let (data, http) = try await fetchData(request)
        guard !data.isEmpty else { throw ImageError.emptyData }

        let context = ImageProcessingContext(
            request: request,
            originalData: data,
            httpResponseStatusCode: http?.statusCode,
            httpResponseHeaders: Self.stringHeaders(from: http)
        )

        // When page processor expects raw / possibly-invalid payloads, decode after intercept.
        var image: ImageData
        if request.skipDecodeUntilProcessed {
            image = try await processFromRawData(data, request: request, context: context)
        } else {
            image = try await decodeAsync(data)
            image = try await applyProcessors(image, request: request, context: context)
        }
        return image
    }

    private func fetchData(_ request: ImageRequest) async throws -> (Data, HTTPURLResponse?) {
        switch request.source {
        case .data(let data):
            return (data, nil)
        case .file(let url):
            if request.options.readFromDiskCache,
               let disk = diskCache,
               let cached = try? disk.data(forKey: request.originalDataCacheKey)
            {
                return (cached, nil)
            }
            let data = try Data(contentsOf: url)
            if request.options.storeOriginalData {
                try? diskCache?.setData(data, forKey: request.originalDataCacheKey)
            }
            return (data, nil)
        case .url:
            if request.options.readFromDiskCache,
               let disk = diskCache,
               let cached = try? disk.data(forKey: request.originalDataCacheKey)
            {
                return (cached, nil)
            }
            let (data, response) = try await dataLoader.data(for: request)
            if request.options.storeOriginalData, !data.isEmpty {
                try? diskCache?.setData(data, forKey: request.originalDataCacheKey)
            }
            return (data, response)
        }
    }

    private func processFromRawData(
        _ data: Data,
        request: ImageRequest,
        context: ImageProcessingContext
    ) async throws -> ImageData {
        // Prefer context-aware processors first (page intercept), then decode if needed.
        var image: ImageData?
        var remaining = request.processors

        // Run the first ContextAware processor that may replace data before a full decode.
        var index = 0
        while index < remaining.count {
            let processor = remaining[index]
            if let contextAware = processor as? any ContextAwareImageProcessor {
                let input = await decodeIfPossible(data) ?? ImageData(
                    width: 1,
                    height: 1,
                    color: .clear
                )
                let output = try await contextAware.process(input, context: context)
                image = output
                remaining.remove(at: index)
                break
            } else {
                index += 1
            }
        }

        if image == nil {
            image = try await decodeAsync(data)
        }

        guard var result = image else {
            throw ImageError.decodeFailed("Unable to produce image after intercept")
        }

        for processor in remaining {
            if let contextAware = processor as? any ContextAwareImageProcessor {
                result = try await contextAware.process(result, context: context)
            } else {
                result = try await processor.process(result)
            }
        }
        return result
    }

    private func applyProcessors(
        _ image: ImageData,
        request: ImageRequest,
        context: ImageProcessingContext
    ) async throws -> ImageData {
        var result = image
        for processor in request.processors {
            if let contextAware = processor as? any ContextAwareImageProcessor {
                result = try await contextAware.process(result, context: context)
            } else {
                result = try await processor.process(result)
            }
        }
        return result
    }

    private func decodeAsync(_ data: Data) async throws -> ImageData {
        try await Task.detached(priority: .userInitiated) {
            try ImageDecoder.decode(data)
        }.value
    }

    private func decodeIfPossible(_ data: Data) async -> ImageData? {
        try? await decodeAsync(data)
    }

    private static func stringHeaders(from response: HTTPURLResponse?) -> [String: String] {
        guard let fields = response?.allHeaderFields else { return [:] }
        var out: [String: String] = [:]
        for (key, value) in fields {
            if let k = key as? String {
                out[k] = String(describing: value)
            }
        }
        return out
    }
}
