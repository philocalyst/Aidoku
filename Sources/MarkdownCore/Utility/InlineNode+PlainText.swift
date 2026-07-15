//
//  InlineNode+PlainText.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

extension Sequence where Element == InlineNode {
    /// Collects a plain-text representation of every inline (ignoring markup).
    public func renderPlainText() -> String {
        collect { inline in
            switch inline {
            case .text(let content):
                return [content]
            case .softBreak:
                return [" "]
            case .lineBreak:
                return ["\n"]
            case .code(let content):
                return [content]
            case .html(let content):
                return [content]
            default:
                return []
            }
        }
        .joined()
    }

    /// Alias for ``renderPlainText()`` used by renderers and tests.
    public var plainText: String { renderPlainText() }
}

extension InlineNode {
    /// Plain-text representation of this inline and its descendants.
    public func renderPlainText() -> String {
        [self].renderPlainText()
    }

    /// Alias for ``renderPlainText()`` used by renderers and tests.
    public var plainText: String { renderPlainText() }
}
