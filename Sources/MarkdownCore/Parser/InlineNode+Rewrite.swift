//
//  InlineNode+Rewrite.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

extension Sequence where Element == InlineNode {
    /// Recursively rewrites each inline with the provided transform.
    public func rewrite(_ r: (InlineNode) throws -> [InlineNode]) rethrows -> [InlineNode] {
        try flatMap { try $0.rewrite(r) }
    }
}

extension InlineNode {
    /// Depth-first rewrite: children first, then the current node.
    public func rewrite(_ r: (InlineNode) throws -> [InlineNode]) rethrows -> [InlineNode] {
        var inline = self
        inline.children = try children.rewrite(r)
        return try r(inline)
    }
}
