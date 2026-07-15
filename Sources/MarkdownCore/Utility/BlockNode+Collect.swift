//
//  BlockNode+Collect.swift
//  MarkdownCore
//

import Foundation

extension Sequence where Element == BlockNode {
    /// Depth-first collection over every block (children first for containers, then self).
    public func collect<Result>(_ c: (BlockNode) throws -> [Result]) rethrows -> [Result] {
        try flatMap { try $0.collect(c) }
    }

    /// Collects results from every inline descendant.
    public func collectInlines<Result>(_ c: (InlineNode) throws -> [Result]) rethrows -> [Result] {
        try flatMap { try $0.collectInlines(c) }
    }
}

extension BlockNode {
    /// Depth-first collection over this block tree.
    public func collect<Result>(_ c: (BlockNode) throws -> [Result]) rethrows -> [Result] {
        try children.collect(c) + c(self)
    }

    /// Collects results from every inline descendant of this block.
    public func collectInlines<Result>(_ c: (InlineNode) throws -> [Result]) rethrows -> [Result] {
        switch self {
        case .blockquote(let children):
            return try children.collectInlines(c)
        case .bulletedList(_, let items):
            return try items.flatMap { try $0.children.collectInlines(c) }
        case .numberedList(_, _, let items):
            return try items.flatMap { try $0.children.collectInlines(c) }
        case .taskList(_, let items):
            return try items.flatMap { try $0.children.collectInlines(c) }
        case .paragraph(let content):
            return try content.collect(c)
        case .heading(_, let content):
            return try content.collect(c)
        case .table(_, let rows):
            return try rows.flatMap { row in
                try row.cells.flatMap { try $0.content.collect(c) }
            }
        default:
            return []
        }
    }
}
