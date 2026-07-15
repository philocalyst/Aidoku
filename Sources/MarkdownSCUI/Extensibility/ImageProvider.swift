//
//  ImageProvider.swift
//  MarkdownSCUI
//

import Foundation
import ImageFormats
import SwiftCrossUI

/// Provides a view that loads and displays a block-level Markdown image.
///
/// Note: SCUI's ``ViewBuilder`` wraps single views in ``TupleView1``. Protocol
/// requirements intentionally omit `@ViewBuilder` so type-erased providers can
/// return ``AnyView`` without a `TupleView1<AnyView>` mismatch.
public protocol MarkdownImageProvider: Sendable {
    associatedtype Body: View
    @MainActor func makeImage(url: URL?) -> Body
}

/// Heap-box for type-erased providers (must live at file scope — nested types
/// cannot be declared inside generic functions in Swift).
private final class MarkdownImageProviderBox<P: MarkdownImageProvider>: @unchecked Sendable {
    let provider: P
    init(_ provider: P) { self.provider = provider }
}

/// Type-erased image provider.
public struct AnyMarkdownImageProvider: MarkdownImageProvider, @unchecked Sendable {
    /// Main-actor only; `@unchecked Sendable` because the captured provider
    /// body is not formally Sendable.
    private let _makeImage: @MainActor (URL?) -> AnyView

    public init<P: MarkdownImageProvider>(_ provider: P) {
        // Heap-box + erase without `@ViewBuilder` (SCUI wraps single views in
        // `TupleView1`, which would break an `AnyView` protocol witness).
        let box = MarkdownImageProviderBox(provider)
        self._makeImage = { url in AnyView(box.provider.makeImage(url: url)) }
    }

    @MainActor
    public func makeImage(url: URL?) -> AnyView {
        _makeImage(url)
    }
}

/// Loads images that appear inside a line of text.
public protocol MarkdownInlineImageProvider: Sendable {
    /// Returns decoded image pixels for the given URL, or nil on failure.
    func image(with url: URL, label: String) async throws -> ImageFormats.Image<RGBA>
}

/// Type-erased inline image provider.
public struct AnyMarkdownInlineImageProvider: MarkdownInlineImageProvider, @unchecked Sendable {
    private let _image: (URL, String) async throws -> ImageFormats.Image<RGBA>

    public init<P: MarkdownInlineImageProvider>(_ provider: P) {
        self._image = { url, label in try await provider.image(with: url, label: label) }
    }

    public func image(with url: URL, label: String) async throws -> ImageFormats.Image<RGBA> {
        try await _image(url, label)
    }
}

// MARK: - Default network providers

/// Default block image provider — async network fetch via `URLSession` + ImageFormats.
public struct DefaultImageProvider: MarkdownImageProvider, Sendable {
    public init() {}

    @MainActor
    public func makeImage(url: URL?) -> some View {
        AsyncMarkdownImage(url: url)
    }
}

extension MarkdownImageProvider where Self == DefaultImageProvider {
    public static var `default`: Self { DefaultImageProvider() }
}

/// Default inline image provider — network fetch + ImageFormats decode.
public struct DefaultInlineImageProvider: MarkdownInlineImageProvider, Sendable {
    public init() {}

    public func image(with url: URL, label: String) async throws -> ImageFormats.Image<RGBA> {
        try await MarkdownImageLoader.load(url: url)
    }
}

extension MarkdownInlineImageProvider where Self == DefaultInlineImageProvider {
    public static var `default`: Self { DefaultInlineImageProvider() }
}

// MARK: - Local file provider

/// Loads images from the local filesystem (`file://` or absolute paths).
public struct LocalFileImageProvider: MarkdownImageProvider, Sendable {
    public var rootDirectory: URL?

    public init(rootDirectory: URL? = nil) {
        self.rootDirectory = rootDirectory
    }

    @MainActor
    public func makeImage(url: URL?) -> some View {
        LocalMarkdownImage(url: url, rootDirectory: rootDirectory)
    }
}

extension MarkdownImageProvider where Self == LocalFileImageProvider {
    public static var localFile: Self { LocalFileImageProvider() }

    public static func localFile(rootDirectory: URL) -> Self {
        LocalFileImageProvider(rootDirectory: rootDirectory)
    }
}

/// Local-file inline image provider.
public struct LocalFileInlineImageProvider: MarkdownInlineImageProvider, Sendable {
    public var rootDirectory: URL?

    public init(rootDirectory: URL? = nil) {
        self.rootDirectory = rootDirectory
    }

    public func image(with url: URL, label: String) async throws -> ImageFormats.Image<RGBA> {
        let resolved = resolveLocalURL(url, root: rootDirectory)
        return try MarkdownImageLoader.loadLocal(url: resolved)
    }
}

// MARK: - Loader helpers

enum MarkdownImageLoader {
    static func load(url: URL) async throws -> ImageFormats.Image<RGBA> {
        if url.isFileURL {
            return try loadLocal(url: url)
        }
        let (data, response) = try await URLSession.shared.data(from: url)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        let bytes = Array(data)
        return try ImageFormats.Image<RGBA>.load(from: bytes)
    }

    static func loadLocal(url: URL) throws -> ImageFormats.Image<RGBA> {
        let data = try Data(contentsOf: url)
        return try ImageFormats.Image<RGBA>.load(from: Array(data))
    }
}

public func resolveLocalURL(_ url: URL, root: URL?) -> URL {
    if url.isFileURL { return url }
    if url.scheme == nil {
        if let root {
            return root.appendingPathComponent(url.relativeString)
        }
        return URL(fileURLWithPath: url.path)
    }
    return url
}

// MARK: - Async image views

struct AsyncMarkdownImage: View {
    let url: URL?
    @State private var image: ImageFormats.Image<RGBA>?
    @State private var failed = false

    var body: some View {
        Group {
            if let image {
                Image(image).resizable()
            } else if failed {
                Color(white: 0.9).frame(width: 24, height: 24)
            } else {
                Color(white: 0.95).frame(width: 24, height: 24)
            }
        }
        .task(id: url?.absoluteString ?? "") {
            guard let url else {
                failed = true
                return
            }
            do {
                image = try await MarkdownImageLoader.load(url: url)
                failed = false
            } catch {
                failed = true
            }
        }
    }
}

struct LocalMarkdownImage: View {
    let url: URL?
    let rootDirectory: URL?
    @State private var image: ImageFormats.Image<RGBA>?
    @State private var failed = false

    var body: some View {
        Group {
            if let image {
                Image(image).resizable()
            } else if failed {
                Color(white: 0.9).frame(width: 24, height: 24)
            } else {
                Color(white: 0.95).frame(width: 24, height: 24)
            }
        }
        .task(id: url?.absoluteString ?? "") {
            guard let url else {
                failed = true
                return
            }
            do {
                let resolved = resolveLocalURL(url, root: rootDirectory)
                image = try MarkdownImageLoader.loadLocal(url: resolved)
                failed = false
            } catch {
                failed = true
            }
        }
    }
}
