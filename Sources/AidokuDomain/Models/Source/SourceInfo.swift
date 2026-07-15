//
//  SourceInfo.swift
//  AidokuDomain
//

/// Display / catalog metadata for an installed or external source.
public struct SourceInfo: Hashable, Codable, Sendable, Identifiable {
    public var id: SourceID { sourceID }

    public var sourceID: SourceID
    public var iconURL: String?
    public var name: String
    public var altNames: [String]
    public var languages: [String]
    public var version: Int
    public var contentRating: SourceContentRating
    public var isExternal: Bool
    public var externalInfo: ExternalSourceInfo?

    public init(
        sourceID: SourceID,
        iconURL: String? = nil,
        name: String,
        altNames: [String] = [],
        languages: [String] = [],
        version: Int = 1,
        contentRating: SourceContentRating = .safe,
        isExternal: Bool = false,
        externalInfo: ExternalSourceInfo? = nil
    ) {
        self.sourceID = sourceID
        self.iconURL = iconURL
        self.name = name
        self.altNames = altNames
        self.languages = languages
        self.version = version
        self.contentRating = contentRating
        self.isExternal = isExternal
        self.externalInfo = externalInfo
    }

    public var isMultiLanguage: Bool {
        languages.isEmpty || languages.count > 1 || languages.first == "multi"
    }
}
