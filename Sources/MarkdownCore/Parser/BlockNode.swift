//
//  BlockNode.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// A block-level node in a GitHub-flavored Markdown document.
public enum BlockNode: Hashable, Sendable {
    case blockquote(children: [BlockNode])
    case bulletedList(isTight: Bool, items: [RawListItem])
    case numberedList(isTight: Bool, start: Int, items: [RawListItem])
    case taskList(isTight: Bool, items: [RawTaskListItem])
    case codeBlock(fenceInfo: String?, content: String)
    case htmlBlock(content: String)
    case paragraph(content: [InlineNode])
    case heading(level: Int, content: [InlineNode])
    case table(columnAlignments: [RawTableColumnAlignment], rows: [RawTableRow])
    case thematicBreak
}

extension BlockNode {
    /// Nested block children for container nodes (blockquote / lists).
    public var children: [BlockNode] {
        switch self {
        case .blockquote(let children):
            return children
        case .bulletedList(_, let items):
            return items.flatMap(\.children)
        case .numberedList(_, _, let items):
            return items.flatMap(\.children)
        case .taskList(_, let items):
            return items.flatMap(\.children)
        default:
            return []
        }
    }

    /// Whether this node is a paragraph.
    public var isParagraph: Bool {
        if case .paragraph = self { return true }
        return false
    }

    /// Stable kind tag for structure dumps / style keys.
    public var kindName: String {
        switch self {
        case .blockquote: return "blockquote"
        case .bulletedList: return "bulletedList"
        case .numberedList: return "numberedList"
        case .taskList: return "taskList"
        case .codeBlock: return "codeBlock"
        case .htmlBlock: return "htmlBlock"
        case .paragraph: return "paragraph"
        case .heading(let level, _): return "heading\(level)"
        case .table: return "table"
        case .thematicBreak: return "thematicBreak"
        }
    }
}

/// A list item in a bulleted or numbered list.
public struct RawListItem: Hashable, Sendable {
    public let children: [BlockNode]

    public init(children: [BlockNode]) {
        self.children = children
    }
}

/// A task-list item with an optional completed state.
public struct RawTaskListItem: Hashable, Sendable {
    public let isCompleted: Bool
    public let children: [BlockNode]

    public init(isCompleted: Bool, children: [BlockNode]) {
        self.isCompleted = isCompleted
        self.children = children
    }
}

/// Column alignment for a GFM table.
public enum RawTableColumnAlignment: Character, Hashable, Sendable {
    case none = "\0"
    case left = "l"
    case center = "c"
    case right = "r"
}

/// A single row in a GFM table.
public struct RawTableRow: Hashable, Sendable {
    public let cells: [RawTableCell]

    public init(cells: [RawTableCell]) {
        self.cells = cells
    }
}

/// A single cell in a GFM table row.
public struct RawTableCell: Hashable, Sendable {
    public let content: [InlineNode]

    public init(content: [InlineNode]) {
        self.content = content
    }
}
