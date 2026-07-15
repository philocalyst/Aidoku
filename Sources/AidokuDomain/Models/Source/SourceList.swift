//
//  SourceList.swift
//  AidokuDomain
//

import Foundation

/// A remote catalog of sources.
public struct SourceList: Hashable, Codable, Sendable, Identifiable {
    public var id: String { url.absoluteString }

    public var url: URL
    public var name: String
    public var feedbackURL: URL?
    public var sources: [ExternalSourceInfo]
    public var legacy: Bool

    public init(
        url: URL,
        name: String,
        feedbackURL: URL? = nil,
        sources: [ExternalSourceInfo] = [],
        legacy: Bool = false
    ) {
        self.url = url
        self.name = name
        self.feedbackURL = feedbackURL
        self.sources = sources
        self.legacy = legacy
    }

    public static func == (lhs: SourceList, rhs: SourceList) -> Bool {
        lhs.url == rhs.url
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(url)
    }
}

/// Codable payload for a source list JSON document (URL supplied externally).
public struct CodableSourceList: Codable, Hashable, Sendable {
    public var name: String
    public var feedbackURL: String?
    public var sources: [ExternalSourceInfo]

    public init(name: String, feedbackURL: String? = nil, sources: [ExternalSourceInfo] = []) {
        self.name = name
        self.feedbackURL = feedbackURL
        self.sources = sources
    }

    public func into(url: URL) -> SourceList {
        SourceList(
            url: url,
            name: name,
            feedbackURL: feedbackURL.flatMap { URL(string: $0) },
            sources: sources.map { $0.with(sourceURL: url) }
        )
    }
}
