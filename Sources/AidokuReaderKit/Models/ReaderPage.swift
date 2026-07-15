//
//  ReaderPage.swift
//  AidokuReaderKit
//

import AidokuDomain
import Foundation

/// Kind of page slot in the reader (content vs chapter-transition chrome).
public enum ReaderPageKind: Int, Sendable, Hashable, Codable, CaseIterable {
    case image
    case text
    case previousTransition
    case nextTransition
}

/// Platform-agnostic page payload for the reader pipeline.
public struct ReaderPage: Sendable, Hashable, Identifiable, Codable {
    public var id: String
    public var chapterID: ChapterID
    public var index: Int
    public var kind: ReaderPageKind

    public var imageURL: String?
    public var base64: String?
    public var text: String?
    /// Archive URL (cbz/zip) when the image lives inside a container.
    public var zipURL: String?
    /// Path inside the zip archive (used with `zipURL`).
    public var zipFilePath: String?

    public var hasDescription: Bool
    public var description: String?

    /// Optional precomputed aspect ratio (height / width). Used by webtoon layout.
    public var aspectRatio: Double?

    public init(
        id: String? = nil,
        chapterID: ChapterID,
        index: Int,
        kind: ReaderPageKind = .image,
        imageURL: String? = nil,
        base64: String? = nil,
        text: String? = nil,
        zipURL: String? = nil,
        zipFilePath: String? = nil,
        hasDescription: Bool = false,
        description: String? = nil,
        aspectRatio: Double? = nil
    ) {
        self.id = id ?? "\(chapterID.description)|\(index)|\(kind.rawValue)"
        self.chapterID = chapterID
        self.index = index
        self.kind = kind
        self.imageURL = imageURL
        self.base64 = base64
        self.text = text
        self.zipURL = zipURL
        self.zipFilePath = zipFilePath
        self.hasDescription = hasDescription
        self.description = description
        self.aspectRatio = aspectRatio
    }

    public var isContentPage: Bool {
        kind == .image || kind == .text
    }

    public var isTextPage: Bool {
        kind == .text || text != nil
    }

    public var isTransition: Bool {
        kind == .previousTransition || kind == .nextTransition
    }

    /// Cache / identity key for image pipelines.
    public var cacheKey: String {
        if let imageURL { return imageURL }
        if let zipURL, let zipFilePath { return "\(zipURL)#\(zipFilePath)" }
        if let base64 { return "b64:\(base64.hashValue)" }
        if let text { return "text:\(text.hashValue)" }
        return id
    }
}

/// Result of resolving a page image (bytes only — decoding is platform-side).
public struct ReaderPageData: Sendable, Hashable {
    public var data: Data
    public var mimeType: String?
    public var width: Int?
    public var height: Int?

    public init(data: Data, mimeType: String? = nil, width: Int? = nil, height: Int? = nil) {
        self.data = data
        self.mimeType = mimeType
        self.width = width
        self.height = height
    }

    public var aspectRatio: Double? {
        guard let width, let height, width > 0 else { return nil }
        return Double(height) / Double(width)
    }
}
