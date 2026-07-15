//
//  InlineNode+Collect.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

extension Sequence where Element == InlineNode {
    /// Depth-first collection over every inline (children first, then self).
    public func collect<Result>(_ c: (InlineNode) throws -> [Result]) rethrows -> [Result] {
        try flatMap { try $0.collect(c) }
    }
}

extension InlineNode {
    /// Depth-first collection over this inline and its descendants.
    public func collect<Result>(_ c: (InlineNode) throws -> [Result]) rethrows -> [Result] {
        try children.collect(c) + c(self)
    }
}
