//
//  CachedAsyncImage.swift
//  AidokuImages
//
//  SwiftCrossUI view that loads images through ImageLoader (no NukeUI).
//

import Foundation
import SwiftCrossUI

#if canImport(ImageFormats)
import ImageFormats
#endif

/// Phase of an async image load, exposed for custom placeholders / error UI.
public enum AsyncImagePhase: Sendable {
    case empty
    case success(ImageData)
    case failure(ImageError)
}

/// SwiftCrossUI image view backed by `ImageLoader` (memory + disk + coalescing).
public struct CachedAsyncImage<Content: View>: View {
    private let request: ImageRequest?
    private let loader: ImageLoader
    private let content: @MainActor (AsyncImagePhase) -> Content

    @State private var phase: AsyncImagePhase = .empty
    @State private var loadGeneration: Int = 0

    public init(
        url: URL?,
        processors: [any ImageProcessor] = [],
        priority: ImagePriority = .normal,
        loader: ImageLoader = .shared,
        @ViewBuilder content: @escaping @MainActor (AsyncImagePhase) -> Content
    ) {
        if let url {
            self.request = ImageRequest(url: url, processors: processors, priority: priority)
        } else {
            self.request = nil
        }
        self.loader = loader
        self.content = content
    }

    public init(
        request: ImageRequest?,
        loader: ImageLoader = .shared,
        @ViewBuilder content: @escaping @MainActor (AsyncImagePhase) -> Content
    ) {
        self.request = request
        self.loader = loader
        self.content = content
    }

    /// Default presentation without a custom content builder (avoids ViewBuilder TupleView wrapping).
    public init(
        url: URL?,
        processors: [any ImageProcessor] = [],
        priority: ImagePriority = .normal,
        loader: ImageLoader = .shared
    ) where Content == DefaultCachedAsyncImageBody {
        if let url {
            self.request = ImageRequest(url: url, processors: processors, priority: priority)
        } else {
            self.request = nil
        }
        self.loader = loader
        self.content = { DefaultCachedAsyncImageBody(phase: $0) }
    }

    public init(
        request: ImageRequest?,
        loader: ImageLoader = .shared
    ) where Content == DefaultCachedAsyncImageBody {
        self.request = request
        self.loader = loader
        self.content = { DefaultCachedAsyncImageBody(phase: $0) }
    }

    public var body: some View {
        content(phase)
            .task(id: request?.cacheKey ?? "nil") {
                await load()
            }
    }

    @MainActor
    private func load() async {
        guard let request else {
            phase = .empty
            return
        }

        if let cached = await loader.cachedImage(for: request) {
            phase = .success(cached)
            return
        }

        phase = .empty
        loadGeneration += 1
        let generation = loadGeneration

        do {
            let image = try await loader.image(for: request)
            guard generation == loadGeneration else { return }
            phase = .success(image)
        } catch let error as ImageError {
            guard generation == loadGeneration else { return }
            phase = .failure(error)
        } catch is CancellationError {
            // View disappeared / task cancelled.
        } catch {
            guard generation == loadGeneration else { return }
            phase = .failure(.network(String(describing: error)))
        }
    }
}

/// Default body for `CachedAsyncImage` without a custom content builder.
public struct DefaultCachedAsyncImageBody: View {
    public let phase: AsyncImagePhase

    public init(phase: AsyncImagePhase) {
        self.phase = phase
    }

    public var body: some View {
        switch phase {
        case .success(let imageData):
            ImageDataView(image: imageData)
        case .failure:
            Text("Image failed")
        case .empty:
            EmptyView()
        }
    }
}

/// Renders `ImageData` via SwiftCrossUI `Image` (`ImageFormats.Image<RGBA>`).
public struct ImageDataView: View {
    public let image: ImageData

    public init(image: ImageData) {
        self.image = image
    }

    public var body: some View {
        #if canImport(ImageFormats)
        SwiftCrossUI.Image(image.asImageFormatsImage()).resizable()
        #else
        Text("\(image.width)×\(image.height)")
        #endif
    }
}

// MARK: - ImageData → SCUI Image helper

extension ImageData {
    /// Build a resizable SwiftCrossUI `Image` when ImageFormats is available.
    public func makeSwiftCrossUIImage() -> SwiftCrossUI.Image? {
        #if canImport(ImageFormats)
        return SwiftCrossUI.Image(asImageFormatsImage()).resizable()
        #else
        return nil
        #endif
    }
}
