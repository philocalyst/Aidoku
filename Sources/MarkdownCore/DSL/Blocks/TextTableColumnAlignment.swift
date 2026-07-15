//
//  TextTableColumnAlignment.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// The position of the contents along the horizontal axis in a table column.
@frozen
public enum TextTableColumnAlignment: Sendable, Hashable {
    case leading, center, trailing
}
