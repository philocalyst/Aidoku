//
//  BulletedList.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// A Markdown bulleted list element.
public struct BulletedList: MarkdownContentProtocol, Sendable {
    public var _markdownContent: MarkdownContent {
        .init(blocks: [.bulletedList(isTight: tight, items: items)])
    }

    private let tight: Bool
    private let items: [RawListItem]

    init(tight: Bool, items: [ListItem]) {
        // Force loose spacing if any of the items contains more than one paragraph
        let hasItemsWithMultipleParagraphs = items.contains { item in
            item.children.filter(\.isParagraph).count > 1
        }

        self.tight = hasItemsWithMultipleParagraphs ? false : tight
        self.items = items.map(\.children).map(RawListItem.init)
    }

    /// Creates a bulleted list with the specified items.
    /// - Parameters:
    ///   - tight: A `Boolean` value that indicates if the list is tight or loose. This parameter is
    ///            ignored if any of the list items contain more than one paragraph.
    ///   - items: A list content builder that returns the items included in the list.
    public init(tight: Bool = true, @ListContentBuilder items: () -> [ListItem]) {
        self.init(tight: tight, items: items())
    }

    /// Creates a bulleted list from a sequence of elements.
    public init<S: Sequence>(
        of sequence: S,
        tight: Bool = true,
        @ListContentBuilder items: (S.Element) -> [ListItem]
    ) {
        self.init(tight: tight, items: sequence.flatMap { items($0) })
    }

    /// Creates a bulleted list from a sequence of strings.
    public init<S: Sequence>(of sequence: S, tight: Bool = true) where S.Element == String {
        self.init(tight: tight, items: sequence.map(ListItem.init(_:)))
    }
}
