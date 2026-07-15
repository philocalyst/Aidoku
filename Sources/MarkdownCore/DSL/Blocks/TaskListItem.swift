//
//  TaskListItem.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// A Markdown task list item.
///
/// You can use task list items to compose task lists.
public struct TaskListItem: Hashable, Sendable {
    /// Whether the task is marked completed.
    public let isCompleted: Bool
    /// Nested block children that form this task list item.
    public let children: [BlockNode]

    /// Creates a task list item from a completion flag and raw block children.
    public init(isCompleted: Bool, children: [BlockNode]) {
        self.isCompleted = isCompleted
        self.children = children
    }

    /// Creates an incomplete single-paragraph task list item from plain text.
    public init(_ text: String) {
        self.init(isCompleted: false, children: [.paragraph(content: [.text(text)])])
    }

    /// Creates a task list item from a Markdown content builder.
    public init(isCompleted: Bool = false, @MarkdownContentBuilder content: () -> MarkdownContent) {
        self.init(isCompleted: isCompleted, children: content().blocks)
    }
}
