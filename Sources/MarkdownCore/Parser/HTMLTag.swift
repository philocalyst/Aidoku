//
//  HTMLTag.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// A lightweight HTML tag name extractor used while rewriting HTML inline nodes.
public struct HTMLTag: Hashable, Sendable {
    /// The lower/upper-case-preserved tag name (e.g. `"sub"`, `"img"`, `"br"`).
    public let name: String

    /// Creates a tag by parsing a fragment such as `"<sub>"`, `"</sub>"`, or `"<br />"`.
    public init?(_ description: String) {
        guard
            let match = Constants.tagExpression.firstMatch(
                in: description,
                range: NSRange(description.startIndex..., in: description)
            ),
            let nameRange = Range(match.range(at: 1), in: description)
        else {
            return nil
        }
        self.name = String(description[nameRange])
    }
}

extension HTMLTag {
    private enum Constants {
        // NSRegularExpression is thread-safe after creation.
        nonisolated(unsafe) static let tagExpression =
            try! NSRegularExpression(pattern: "<\\/?([a-zA-Z0-9]+)[^>]*>")
    }
}
