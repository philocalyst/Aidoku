//
//  PageDTO.swift
//  AidokuDomain
//

import Foundation

/// Optional key/value context attached to remote image requests (headers, cookies, etc.).
public typealias PageContext = [String: String]

/// Role of a page within the reader page strip.
public enum PageKind: Int, Codable, Sendable, CaseIterable, Hashable {
    case imagePage = 0
    case prevInfoPage = 1
    case nextInfoPage = 2
}

/// Content payload for a reader page — no UIKit/AppKit image types.
public enum PageContent: Hashable, Codable, Sendable {
    /// Remote or file URL image, optionally with request context.
    case imageURL(URL, context: PageContext?)
    /// Base64-encoded image bytes (legacy sources).
    case base64(String)
    /// Raw image/file bytes already loaded (processed data ref).
    case data(Data)
    /// Plain text or markdown body.
    case text(String)
    /// Entry inside a local zip/cbz archive.
    case zipEntry(archiveURL: URL, filePath: String)

    public var isText: Bool {
        if case .text = self { return true }
        return false
    }
}

/// Platform-agnostic reader page.
public struct PageDTO: Hashable, Codable, Sendable, Identifiable {
    public var id: String { key }

    public var kind: PageKind
    public var chapterID: ChapterID
    public var index: Int
    public var content: PageContent
    public var thumbnailURL: String?
    public var hasDescription: Bool
    public var description: String?

    public init(
        kind: PageKind = .imagePage,
        chapterID: ChapterID,
        index: Int = 0,
        content: PageContent,
        thumbnailURL: String? = nil,
        hasDescription: Bool = false,
        description: String? = nil
    ) {
        self.kind = kind
        self.chapterID = chapterID
        self.index = index
        self.content = content
        self.thumbnailURL = thumbnailURL
        self.hasDescription = hasDescription
        self.description = description
    }

    /// Stable cache key: `chapterKey|index`.
    public var key: String {
        "\(chapterID.chapterKey)|\(index)"
    }

    public var isTextPage: Bool {
        switch content {
        case .text:
            return true
        case .zipEntry(_, let filePath):
            return filePath.lowercased().hasSuffix(".txt")
                || filePath.lowercased().hasSuffix(".md")
                || filePath.lowercased().hasSuffix(".markdown")
        default:
            return false
        }
    }

    // MARK: Convenience constructors

    public static func imageURL(
        _ url: URL,
        context: PageContext? = nil,
        chapterID: ChapterID,
        index: Int = 0
    ) -> PageDTO {
        PageDTO(chapterID: chapterID, index: index, content: .imageURL(url, context: context))
    }

    public static func base64(
        _ string: String,
        chapterID: ChapterID,
        index: Int = 0
    ) -> PageDTO {
        PageDTO(chapterID: chapterID, index: index, content: .base64(string))
    }

    public static func data(
        _ data: Data,
        chapterID: ChapterID,
        index: Int = 0
    ) -> PageDTO {
        PageDTO(chapterID: chapterID, index: index, content: .data(data))
    }

    public static func text(
        _ text: String,
        chapterID: ChapterID,
        index: Int = 0
    ) -> PageDTO {
        PageDTO(chapterID: chapterID, index: index, content: .text(text))
    }

    public static func zipEntry(
        archiveURL: URL,
        filePath: String,
        chapterID: ChapterID,
        index: Int = 0
    ) -> PageDTO {
        PageDTO(chapterID: chapterID, index: index, content: .zipEntry(archiveURL: archiveURL, filePath: filePath))
    }
}
