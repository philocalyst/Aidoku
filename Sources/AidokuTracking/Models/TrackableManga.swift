//
//  TrackableManga.swift
//  AidokuTracking
//

import AidokuDomain
import Foundation

/// Lightweight manga reference for tracking APIs (avoids AidokuRunner dependency).
public struct TrackableManga: Sendable, Hashable, Equatable {
    public let sourceKey: String
    public let mangaKey: String
    public let title: String
    public let coverURL: String?
    public let description: String?

    public init(
        sourceKey: String,
        mangaKey: String,
        title: String,
        coverURL: String? = nil,
        description: String? = nil
    ) {
        self.sourceKey = sourceKey
        self.mangaKey = mangaKey
        self.title = title
        self.coverURL = coverURL
        self.description = description
    }

    public init(_ manga: MangaDTO) {
        self.sourceKey = manga.id.sourceID.rawValue
        self.mangaKey = manga.id.mangaKey
        self.title = manga.title
        self.coverURL = manga.coverURL
        self.description = manga.description
    }

    public var uniqueKey: String {
        "\(sourceKey).\(mangaKey)"
    }
}
