//
//  BlockNode+Rewrite.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

extension Sequence where Element == BlockNode {
    /// Recursively rewrites each block with the provided transform.
    public func rewrite(_ r: (BlockNode) throws -> [BlockNode]) rethrows -> [BlockNode] {
        try flatMap { try $0.rewrite(r) }
    }

    /// Recursively rewrites every inline descendant with the provided transform.
    public func rewrite(_ r: (InlineNode) throws -> [InlineNode]) rethrows -> [BlockNode] {
        try flatMap { try $0.rewrite(r) }
    }
}

extension BlockNode {
    /// Recursively rewrites this block and its nested blocks.
    public func rewrite(_ r: (BlockNode) throws -> [BlockNode]) rethrows -> [BlockNode] {
        switch self {
        case .blockquote(let children):
            return try r(.blockquote(children: children.rewrite(r)))
        case .bulletedList(let isTight, let items):
            return try r(
                .bulletedList(
                    isTight: isTight,
                    items: try items.map {
                        RawListItem(children: try $0.children.rewrite(r))
                    }
                )
            )
        case .numberedList(let isTight, let start, let items):
            return try r(
                .numberedList(
                    isTight: isTight,
                    start: start,
                    items: try items.map {
                        RawListItem(children: try $0.children.rewrite(r))
                    }
                )
            )
        case .taskList(let isTight, let items):
            return try r(
                .taskList(
                    isTight: isTight,
                    items: try items.map {
                        RawTaskListItem(
                            isCompleted: $0.isCompleted,
                            children: try $0.children.rewrite(r)
                        )
                    }
                )
            )
        default:
            return try r(self)
        }
    }

    /// Recursively rewrites every inline descendant of this block.
    public func rewrite(_ r: (InlineNode) throws -> [InlineNode]) rethrows -> [BlockNode] {
        switch self {
        case .blockquote(let children):
            return [.blockquote(children: try children.rewrite(r))]
        case .bulletedList(let isTight, let items):
            return [
                .bulletedList(
                    isTight: isTight,
                    items: try items.map {
                        RawListItem(children: try $0.children.rewrite(r))
                    }
                )
            ]
        case .numberedList(let isTight, let start, let items):
            return [
                .numberedList(
                    isTight: isTight,
                    start: start,
                    items: try items.map {
                        RawListItem(children: try $0.children.rewrite(r))
                    }
                )
            ]
        case .taskList(let isTight, let items):
            return [
                .taskList(
                    isTight: isTight,
                    items: try items.map {
                        RawTaskListItem(
                            isCompleted: $0.isCompleted,
                            children: try $0.children.rewrite(r)
                        )
                    }
                )
            ]
        case .paragraph(let content):
            return [.paragraph(content: try content.rewrite(r))]
        case .heading(let level, let content):
            return [.heading(level: level, content: try content.rewrite(r))]
        case .table(let columnAlignments, let rows):
            return [
                .table(
                    columnAlignments: columnAlignments,
                    rows: try rows.map { row in
                        RawTableRow(
                            cells: try row.cells.map { cell in
                                RawTableCell(content: try cell.content.rewrite(r))
                            }
                        )
                    }
                )
            ]
        default:
            return [self]
        }
    }
}
