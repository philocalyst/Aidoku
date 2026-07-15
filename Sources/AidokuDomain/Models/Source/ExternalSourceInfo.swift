//
//  ExternalSourceInfo.swift
//  AidokuDomain
//

import Foundation

/// Catalog entry for a source available from a source list.
public struct ExternalSourceInfo: Hashable, Codable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var version: Int
    public var iconURL: String?
    public var downloadURL: String?
    public var languages: [String]?
    public var contentRating: SourceContentRating?
    public var altNames: [String]?
    public var baseURL: String?
    public var minAppVersion: String?
    public var maxAppVersion: String?

    // Legacy fields
    public var lang: String?
    public var nsfw: Int?
    public var file: String?
    public var icon: String?

    /// Base URL of the source list this entry came from (not encoded in list JSON).
    public var sourceURL: URL? = nil

    public init(
        id: String,
        name: String,
        version: Int,
        iconURL: String? = nil,
        downloadURL: String? = nil,
        languages: [String]? = nil,
        contentRating: SourceContentRating? = nil,
        altNames: [String]? = nil,
        baseURL: String? = nil,
        minAppVersion: String? = nil,
        maxAppVersion: String? = nil,
        lang: String? = nil,
        nsfw: Int? = nil,
        file: String? = nil,
        icon: String? = nil,
        sourceURL: URL? = nil
    ) {
        self.id = id
        self.name = name
        self.version = version
        self.iconURL = iconURL
        self.downloadURL = downloadURL
        self.languages = languages
        self.contentRating = contentRating
        self.altNames = altNames
        self.baseURL = baseURL
        self.minAppVersion = minAppVersion
        self.maxAppVersion = maxAppVersion
        self.lang = lang
        self.nsfw = nsfw
        self.file = file
        self.icon = icon
        self.sourceURL = sourceURL
    }

    public var fileURL: URL? {
        sourceURL.flatMap { base in
            if let downloadURL {
                URL(string: downloadURL, relativeTo: base)
            } else if let file {
                URL(string: "sources/\(file)", relativeTo: base)
            } else {
                nil
            }
        }
    }

    public var resolvedIconURL: URL? {
        sourceURL.flatMap { base in
            if let iconURL {
                URL(string: iconURL, relativeTo: base)
            } else if let icon {
                URL(string: "icons/\(icon)", relativeTo: base)
            } else {
                nil
            }
        }
    }

    public var resolvedContentRating: SourceContentRating {
        if let contentRating {
            return contentRating
        }
        if let nsfw, let rating = SourceContentRating(rawValue: nsfw) {
            return rating
        }
        return .safe
    }

    public var resolvedLanguages: [String] {
        languages ?? lang.map { [$0] } ?? []
    }

    public func with(sourceURL: URL) -> ExternalSourceInfo {
        var copy = self
        copy.sourceURL = sourceURL
        return copy
    }

    public func toSourceInfo() -> SourceInfo {
        SourceInfo(
            sourceID: SourceID(id),
            iconURL: resolvedIconURL?.absoluteString,
            name: name,
            altNames: altNames ?? [],
            languages: resolvedLanguages,
            version: version,
            contentRating: resolvedContentRating,
            isExternal: true,
            externalInfo: self
        )
    }

    enum CodingKeys: String, CodingKey {
        case id, name, version, iconURL, downloadURL, languages, contentRating
        case altNames, baseURL, minAppVersion, maxAppVersion
        case lang, nsfw, file, icon
        // sourceURL is runtime-only
    }
}
