//
//  MarkdownViewStyles.swift
//  MarkdownSCUI
//
//  SCUI ViewBuilder block-style overrides (MarkdownCore theme is pure data only).
//

import Foundation
import MarkdownCore
import SwiftCrossUI

// MARK: - Configurations

/// Configuration passed to block style implementations.
public struct BlockConfiguration: @unchecked Sendable {
    public let label: AnyView
    public let content: MarkdownContent

    public init(label: AnyView, content: MarkdownContent) {
        self.label = label
        self.content = content
    }
}

/// Configuration for code blocks.
public struct CodeBlockConfiguration: @unchecked Sendable {
    public let language: String?
    public let content: String
    public let label: AnyView

    public init(language: String?, content: String, label: AnyView) {
        self.language = language
        self.content = content
        self.label = label
    }
}

/// Configuration for list markers.
public struct ListMarkerConfiguration: Sendable {
    public let listLevel: Int
    public let itemNumber: Int

    public init(listLevel: Int, itemNumber: Int) {
        self.listLevel = listLevel
        self.itemNumber = itemNumber
    }
}

/// Configuration for task list markers.
public struct TaskListMarkerConfiguration: Sendable {
    public let isCompleted: Bool

    public init(isCompleted: Bool) {
        self.isCompleted = isCompleted
    }
}

/// Configuration for table cells.
public struct TableCellConfiguration: @unchecked Sendable {
    public let row: Int
    public let column: Int
    public let label: AnyView
    /// GFM column alignment for this cell (from the table header separator row).
    public let alignment: RawTableColumnAlignment

    public init(
        row: Int,
        column: Int,
        label: AnyView,
        alignment: RawTableColumnAlignment = .none
    ) {
        self.row = row
        self.column = column
        self.label = label
        self.alignment = alignment
    }
}

// MARK: - Protocol-based block styles

/// A type that customizes the appearance of a Markdown block.
///
/// SCUI's ``ViewBuilder`` wraps single views in ``TupleView1``. Protocol
/// requirements intentionally omit `@ViewBuilder` so type-erased styles can
/// return ``AnyView`` without a `TupleView1<AnyView>` mismatch. Call-site
/// fluent builders still accept `@ViewBuilder` closures.
public protocol MarkdownBlockStyle: Sendable {
    associatedtype Configuration
    associatedtype Body: View
    @MainActor func makeBody(configuration: Configuration) -> Body
}

/// Heap boxes for type-erased styles (file-scope — nested types cannot live
/// inside generic functions in Swift).
private final class MarkdownBlockStyleBox<S: MarkdownBlockStyle>: @unchecked Sendable {
    let style: S
    init(_ style: S) { self.style = style }
}

private final class MarkdownBlockBodyBox<Configuration, Body: View>: @unchecked Sendable {
    let body: @MainActor (Configuration) -> Body
    init(_ body: @escaping @MainActor (Configuration) -> Body) {
        self.body = body
    }
}

/// Type-erased block style storage used by ``MarkdownViewStyles``.
///
/// Marked `@unchecked Sendable` because view-builder closures are `@MainActor`
/// and not formally `Sendable`; they are only invoked on the main actor.
public struct AnyMarkdownBlockStyle<Configuration>: @unchecked Sendable {
    /// Stored without a `@Sendable` requirement — call sites pass ordinary
    /// `@ViewBuilder` closures. Safety relies on main-actor invocation only.
    private let _makeBody: @MainActor (Configuration) -> AnyView

    public init<S: MarkdownBlockStyle>(_ style: S) where S.Configuration == Configuration {
        // Heap-box the style so forming the escaping MainActor closure does not
        // trigger a Swift 6 "sending style" data-race diagnostic.
        let box = MarkdownBlockStyleBox(style)
        self._makeBody = { configuration in
            AnyView(box.style.makeBody(configuration: configuration))
        }
    }

    /// Creates a style from a ViewBuilder body. The `@ViewBuilder` attribute is
    /// applied at the parameter so multi-statement bodies work; the result is
    /// immediately erased to ``AnyView`` (no protocol `@ViewBuilder` re-wrap).
    public init<Body: View>(
        @ViewBuilder body: @escaping @MainActor (Configuration) -> Body
    ) {
        // Heap-box the non-Sendable view-builder closure for the same reason.
        let box = MarkdownBlockBodyBox(body)
        self._makeBody = { configuration in
            AnyView(box.body(configuration))
        }
    }

    @MainActor
    public func makeBody(configuration: Configuration) -> AnyView {
        _makeBody(configuration)
    }
}

extension AnyMarkdownBlockStyle where Configuration == Void {
    public init<Body: View>(@ViewBuilder body: @escaping @MainActor () -> Body) {
        self.init { (_: Void) in body() }
    }
}

// MARK: - View style bag

/// Optional SCUI ViewBuilder overrides layered on top of ``MarkdownCore/MarkdownTheme``.
public struct MarkdownViewStyles: Sendable {
    public var headingStyles: [AnyMarkdownBlockStyle<BlockConfiguration>?]
    public var paragraphStyle: AnyMarkdownBlockStyle<BlockConfiguration>?
    public var blockquoteStyle: AnyMarkdownBlockStyle<BlockConfiguration>?
    public var codeBlockStyle: AnyMarkdownBlockStyle<CodeBlockConfiguration>?
    public var imageStyle: AnyMarkdownBlockStyle<BlockConfiguration>?
    public var listStyle: AnyMarkdownBlockStyle<BlockConfiguration>?
    public var listItemStyle: AnyMarkdownBlockStyle<BlockConfiguration>?
    public var tableStyle: AnyMarkdownBlockStyle<BlockConfiguration>?
    public var tableCellStyle: AnyMarkdownBlockStyle<TableCellConfiguration>?
    public var thematicBreakStyle: AnyMarkdownBlockStyle<Void>?
    public var bulletedListMarkerStyle: AnyMarkdownBlockStyle<ListMarkerConfiguration>?
    public var numberedListMarkerStyle: AnyMarkdownBlockStyle<ListMarkerConfiguration>?
    public var taskListMarkerStyle: AnyMarkdownBlockStyle<TaskListMarkerConfiguration>?

    public init() {
        self.headingStyles = Array(repeating: nil, count: 6)
        self.paragraphStyle = nil
        self.blockquoteStyle = nil
        self.codeBlockStyle = nil
        self.imageStyle = nil
        self.listStyle = nil
        self.listItemStyle = nil
        self.tableStyle = nil
        self.tableCellStyle = nil
        self.thematicBreakStyle = nil
        self.bulletedListMarkerStyle = nil
        self.numberedListMarkerStyle = nil
        self.taskListMarkerStyle = nil
    }

    public func headingStyle(level: Int) -> AnyMarkdownBlockStyle<BlockConfiguration>? {
        let idx = max(0, min(level - 1, 5))
        return headingStyles[idx]
    }
}

// MARK: - Fluent builders (ViewBuilder overrides)

extension MarkdownViewStyles {
    public func paragraphStyle<Body: View>(
        @ViewBuilder body: @escaping @MainActor (BlockConfiguration) -> Body
    ) -> MarkdownViewStyles {
        var s = self
        s.paragraphStyle = AnyMarkdownBlockStyle(body: body)
        return s
    }

    public func blockquoteStyle<Body: View>(
        @ViewBuilder body: @escaping @MainActor (BlockConfiguration) -> Body
    ) -> MarkdownViewStyles {
        var s = self
        s.blockquoteStyle = AnyMarkdownBlockStyle(body: body)
        return s
    }

    public func codeBlockStyle<Body: View>(
        @ViewBuilder body: @escaping @MainActor (CodeBlockConfiguration) -> Body
    ) -> MarkdownViewStyles {
        var s = self
        s.codeBlockStyle = AnyMarkdownBlockStyle(body: body)
        return s
    }

    public func headingStyle<Body: View>(
        level: Int,
        @ViewBuilder body: @escaping @MainActor (BlockConfiguration) -> Body
    ) -> MarkdownViewStyles {
        var s = self
        let idx = max(0, min(level - 1, 5))
        s.headingStyles[idx] = AnyMarkdownBlockStyle(body: body)
        return s
    }

    public func listItemStyle<Body: View>(
        @ViewBuilder body: @escaping @MainActor (BlockConfiguration) -> Body
    ) -> MarkdownViewStyles {
        var s = self
        s.listItemStyle = AnyMarkdownBlockStyle(body: body)
        return s
    }

    public func tableStyle<Body: View>(
        @ViewBuilder body: @escaping @MainActor (BlockConfiguration) -> Body
    ) -> MarkdownViewStyles {
        var s = self
        s.tableStyle = AnyMarkdownBlockStyle(body: body)
        return s
    }

    public func thematicBreakStyle<Body: View>(
        @ViewBuilder body: @escaping @MainActor () -> Body
    ) -> MarkdownViewStyles {
        var s = self
        s.thematicBreakStyle = AnyMarkdownBlockStyle(body: body)
        return s
    }

    public func imageStyle<Body: View>(
        @ViewBuilder body: @escaping @MainActor (BlockConfiguration) -> Body
    ) -> MarkdownViewStyles {
        var s = self
        s.imageStyle = AnyMarkdownBlockStyle(body: body)
        return s
    }

    public func listStyle<Body: View>(
        @ViewBuilder body: @escaping @MainActor (BlockConfiguration) -> Body
    ) -> MarkdownViewStyles {
        var s = self
        s.listStyle = AnyMarkdownBlockStyle(body: body)
        return s
    }

    public func tableCellStyle<Body: View>(
        @ViewBuilder body: @escaping @MainActor (TableCellConfiguration) -> Body
    ) -> MarkdownViewStyles {
        var s = self
        s.tableCellStyle = AnyMarkdownBlockStyle(body: body)
        return s
    }

    public func bulletedListMarkerStyle<Body: View>(
        @ViewBuilder body: @escaping @MainActor (ListMarkerConfiguration) -> Body
    ) -> MarkdownViewStyles {
        var s = self
        s.bulletedListMarkerStyle = AnyMarkdownBlockStyle(body: body)
        return s
    }

    public func numberedListMarkerStyle<Body: View>(
        @ViewBuilder body: @escaping @MainActor (ListMarkerConfiguration) -> Body
    ) -> MarkdownViewStyles {
        var s = self
        s.numberedListMarkerStyle = AnyMarkdownBlockStyle(body: body)
        return s
    }

    public func taskListMarkerStyle<Body: View>(
        @ViewBuilder body: @escaping @MainActor (TaskListMarkerConfiguration) -> Body
    ) -> MarkdownViewStyles {
        var s = self
        s.taskListMarkerStyle = AnyMarkdownBlockStyle(body: body)
        return s
    }
}
