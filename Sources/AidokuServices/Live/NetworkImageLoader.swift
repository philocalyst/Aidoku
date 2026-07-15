//
//  NetworkImageLoader.swift
//  AidokuServices
//
//  ImageLoading facade over AidokuNetworking + optional disk cache.
//

import AidokuDomain
import AidokuImages
import AidokuNetworking
import Foundation

/// Production image byte loader using the shared network client and disk cache.
public struct NetworkImageLoader: ImageLoading {
    private let network: AidokuNetworking.NetworkClient
    private let diskCache: AidokuImages.DiskCache?

    public init(network: AidokuNetworking.NetworkClient, diskCache: AidokuImages.DiskCache? = nil) {
        self.network = network
        self.diskCache = diskCache
    }

    public func loadImage(from url: URL) async throws -> LoadedImage {
        if url.isFileURL {
            let data = try Data(contentsOf: url)
            return LoadedImage(data: data, sourceURL: url)
        }

        let cacheKey = url.absoluteString
        if let diskCache, let cached = try? diskCache.data(forKey: cacheKey) {
            return LoadedImage(data: cached, sourceURL: url)
        }

        let response = try await network.dataRequiringSuccess(for: .get(url))
        try? diskCache?.setData(response.data, forKey: cacheKey)
        let mime = response.headers.first { $0.key.lowercased() == "content-type" }?.value
        return LoadedImage(data: response.data, mimeType: mime, sourceURL: url)
    }
}

/// ImageLoading adapter around `AidokuImages.ImageLoader` that returns re-encoded PNG-ish RGBA dump.
/// Prefer `NetworkImageLoader` for covers (original bytes); this path is for processed pipeline parity.
public struct PipelineImageLoader: ImageLoading {
    private let loader: AidokuImages.ImageLoader

    public init(loader: AidokuImages.ImageLoader) {
        self.loader = loader
    }

    public func loadImage(from url: URL) async throws -> LoadedImage {
        let request: AidokuImages.ImageRequest
        if url.isFileURL {
            request = AidokuImages.ImageRequest(fileURL: url)
        } else {
            request = AidokuImages.ImageRequest(url: url)
        }
        let image = try await loader.image(for: request)
        // Return raw RGBA as a simple binary payload for hosts that re-decode via ImageFormats.
        let data = Data(image.rgba)
        return LoadedImage(data: data, mimeType: "image/vnd.aidoku.rgba", sourceURL: url)
    }
}
