//
//  BlockViews.swift
//  MarkdownSCUI
//
//  All block-level Markdown renderers for SwiftCrossUI.
//

import Foundation
import MarkdownCore
import SwiftCrossUI

// MARK: - Block dispatcher

struct BlockNodeView: View {
    let block: BlockNode
    let index: Int

    var body: some View {
        switch block {
        case .paragraph(let content):
            ParagraphBlockView(content: content, index: index)
        case .heading(let level, let content):
            HeadingBlockView(level: level, content: content, index: index)
        case .blockquote(let children):
            BlockquoteBlockView(children: children, index: index)
        case .codeBlock(let fenceInfo, let content):
            CodeBlockView(fenceInfo: fenceInfo, content: content, index: index)
        case .htmlBlock(let content):
            HTMLBlockView(content: content, index: index)
        case .bulletedList(let isTight, let items):
            BulletedListView(isTight: isTight, items: items, index: index)
        case .numberedList(let isTight, let start, let items):
            NumberedListView(isTight: isTight, start: start, items: items, index: index)
        case .taskList(let isTight, let items):
            TaskListView(isTight: isTight, items: items, index: index)
        case .table(let alignments, let rows):
            TableBlockView(alignments: alignments, rows: rows, index: index)
        case .thematicBreak:
            ThematicBreakView(index: index)
        }
    }
}

// MARK: - Spacing helper

private extension View {
    func markdownBlockPadding(_ insets: EdgeInsets) -> some View {
        padding(insets)
    }
}

// MARK: - Paragraph

struct ParagraphBlockView: View {
    let content: [InlineNode]
    let index: Int

    @Environment(\.markdownTheme) private var theme
    @Environment(\.markdownViewStyles) private var viewStyles
    @Environment(\.markdownImageProvider) private var imageProvider
    @Environment(\.markdownImageBaseURL) private var imageBaseURL

    var body: some View {
        let label = AnyView(paragraphLabel)
        let configuration = BlockConfiguration(
            label: label,
            content: MarkdownContent(block: .paragraph(content: content))
        )

        if isSoleImage(content), let imageStyle = viewStyles.imageStyle {
            imageStyle.makeBody(configuration: configuration)
                .markdownBlockPadding(theme.paragraphSpacing)
        } else if let style = viewStyles.paragraphStyle {
            style.makeBody(configuration: configuration)
                .markdownBlockPadding(theme.paragraphSpacing)
        } else {
            paragraphLabel
                .markdownBlockPadding(theme.paragraphSpacing)
        }
    }

    private var paragraphLabel: AnyView {
        if isSoleImage(content) {
            let source = imageSource(content)
            let url = resolveImageURL(source)
            return AnyView(
                imageProvider.makeImage(url: url)
                    .frame(maxWidth: .infinity, alignment: .leading)
            )
        }
        return AnyView(InlineTextView(inlines: content))
    }

    private func isSoleImage(_ inlines: [InlineNode]) -> Bool {
        let meaningful = inlines.filter {
            if case .softBreak = $0 { return false }
            if case .text(let s) = $0 { return !s.trimmingCharacters(in: .whitespaces).isEmpty }
            return true
        }
        guard meaningful.count == 1, case .image = meaningful[0] else { return false }
        return true
    }

    private func imageSource(_ inlines: [InlineNode]) -> String {
        for inline in inlines {
            if case .image(let source, _) = inline { return source }
        }
        return ""
    }

    private func resolveImageURL(_ source: String) -> URL? {
        if let absolute = URL(string: source), absolute.scheme != nil {
            return absolute
        }
        if let imageBaseURL {
            return URL(string: source, relativeTo: imageBaseURL)?.absoluteURL
        }
        return URL(string: source)
    }
}

// MARK: - Heading

struct HeadingBlockView: View {
    let level: Int
    let content: [InlineNode]
    let index: Int

    @Environment(\.markdownTheme) private var theme
    @Environment(\.markdownViewStyles) private var viewStyles

    var body: some View {
        let attrs = theme.headingFont(level: level)
        let label = AnyView(InlineTextView(inlines: content, baseAttributes: attrs))
        let spacing = theme.headingSpacing(level: level)

        if let style = viewStyles.headingStyle(level: level) {
            style.makeBody(
                configuration: BlockConfiguration(
                    label: label,
                    content: MarkdownContent(block: .heading(level: level, content: content))
                )
            )
            .markdownBlockPadding(spacing)
        } else {
            VStack(alignment: .leading, spacing: 4) {
                InlineTextView(inlines: content, baseAttributes: attrs)
                if level <= 2 {
                    Divider()
                        .background(theme.thematicBreakColor)
                }
            }
            .markdownBlockPadding(spacing)
        }
    }
}

// MARK: - Blockquote

struct BlockquoteBlockView: View {
    let children: [BlockNode]
    let index: Int

    @Environment(\.markdownTheme) private var theme
    @Environment(\.markdownViewStyles) private var viewStyles

    var body: some View {
        let label = AnyView(
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(children.enumerated()), id: \.offset) { idx, child in
                    BlockNodeView(block: child, index: idx)
                }
            }
        )

        if let style = viewStyles.blockquoteStyle {
            style.makeBody(
                configuration: BlockConfiguration(
                    label: label,
                    content: MarkdownContent(block: .blockquote(children: children))
                )
            )
            .markdownBlockPadding(theme.blockquoteSpacing)
        } else {
            HStack(alignment: .top, spacing: 0) {
                if theme.blockquoteBarWidth > 0 {
                    theme.blockquoteBarColor
                        .frame(width: theme.blockquoteBarWidth)
                }
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(children.enumerated()), id: \.offset) { idx, child in
                        BlockNodeView(block: child, index: idx)
                    }
                }
                .padding(.leading, theme.blockquoteBarWidth > 0 ? 12 : 16)
                .padding(.trailing, 8)
            }
            .background(theme.blockquote.backgroundColor?.scuiColor ?? Color.clear)
            .markdownBlockPadding(theme.blockquoteSpacing)
        }
    }
}

// MARK: - Code block

struct CodeBlockView: View {
    let fenceInfo: String?
    let content: String
    let index: Int

    @Environment(\.markdownTheme) private var theme
    @Environment(\.markdownViewStyles) private var viewStyles
    @Environment(\.markdownCodeSyntaxHighlighter) private var highlighter

    var body: some View {
        let stripped = content.hasSuffix("\n") ? String(content.dropLast()) : content
        let language = fenceInfo?.split(separator: " ").first.map(String.init) ?? fenceInfo
        let runs = highlighter.highlightCode(stripped, language: language)
        let baseSize = max(theme.code.fontProperties.scaledSize, 12)
        let pad = theme.codeBlock.padding.top.scuiPoints(relativeTo: theme.baseFontProperties)
        let label = AnyView(
            ScrollView(.horizontal) {
                TextRunsView(runs: runs, basePointSize: baseSize)
                    .padding(max(pad, 12))
            }
        )

        if let style = viewStyles.codeBlockStyle {
            style.makeBody(
                configuration: CodeBlockConfiguration(
                    language: language,
                    content: stripped,
                    label: label
                )
            )
            .markdownBlockPadding(theme.codeBlockSpacing)
        } else {
            ScrollView(.horizontal) {
                TextRunsView(runs: runs, basePointSize: baseSize)
                    .padding(max(pad, 12))
            }
            .background(theme.codeBlockBackground)
            .markdownBlockPadding(theme.codeBlockSpacing)
        }
    }
}

// MARK: - HTML block (passthrough as monospaced text)

struct HTMLBlockView: View {
    let content: String
    let index: Int

    @Environment(\.markdownTheme) private var theme

    var body: some View {
        Text(content)
            .font(theme.code.resolvedFont())
            .padding(.bottom, 12)
    }
}

// MARK: - Lists

struct BulletedListView: View {
    let isTight: Bool
    let items: [RawListItem]
    let index: Int

    @Environment(\.markdownTheme) private var theme
    @Environment(\.markdownViewStyles) private var viewStyles
    @Environment(\.markdownListLevel) private var listLevel

    var body: some View {
        let label = AnyView(listBody)
        if let style = viewStyles.listStyle {
            style.makeBody(
                configuration: BlockConfiguration(
                    label: label,
                    content: MarkdownContent(
                        block: .bulletedList(isTight: isTight, items: items)
                    )
                )
            )
            .markdownBlockPadding(theme.listSpacing)
        } else {
            listBody
                .markdownBlockPadding(theme.listSpacing)
        }
    }

    private var listBody: some View {
        VStack(alignment: .leading, spacing: isTight ? 2 : 8) {
            ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                ListItemRow(
                    markerView: bulletMarker(itemNumber: idx + 1),
                    itemIndex: idx,
                    children: item.children
                )
            }
        }
        .environment(\.markdownListLevel, listLevel + 1)
    }

    private func bulletMarker(itemNumber: Int) -> AnyView {
        let configuration = ListMarkerConfiguration(listLevel: listLevel, itemNumber: itemNumber)
        if let style = viewStyles.bulletedListMarkerStyle {
            return style.makeBody(configuration: configuration)
        }
        return AnyView(
            Text(theme.bulletMarker(level: listLevel))
                .foregroundColor(
                    theme.listMarker.foregroundColor?.scuiColor
                        ?? theme.text.scuiForegroundColor
                        ?? Color.gray
                )
                .frame(width: 24, alignment: .trailing)
        )
    }
}

struct NumberedListView: View {
    let isTight: Bool
    let start: Int
    let items: [RawListItem]
    let index: Int

    @Environment(\.markdownTheme) private var theme
    @Environment(\.markdownViewStyles) private var viewStyles
    @Environment(\.markdownListLevel) private var listLevel

    var body: some View {
        let label = AnyView(listBody)
        if let style = viewStyles.listStyle {
            style.makeBody(
                configuration: BlockConfiguration(
                    label: label,
                    content: MarkdownContent(
                        block: .numberedList(isTight: isTight, start: start, items: items)
                    )
                )
            )
            .markdownBlockPadding(theme.listSpacing)
        } else {
            listBody
                .markdownBlockPadding(theme.listSpacing)
        }
    }

    private var listBody: some View {
        VStack(alignment: .leading, spacing: isTight ? 2 : 8) {
            ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                ListItemRow(
                    markerView: numberedMarker(number: start + idx),
                    itemIndex: idx,
                    children: item.children
                )
            }
        }
        .environment(\.markdownListLevel, listLevel + 1)
    }

    private func numberedMarker(number: Int) -> AnyView {
        let configuration = ListMarkerConfiguration(listLevel: listLevel, itemNumber: number)
        if let style = viewStyles.numberedListMarkerStyle {
            return style.makeBody(configuration: configuration)
        }
        return AnyView(
            Text(theme.numberedMarker(index: number, level: listLevel))
                .foregroundColor(
                    theme.listMarker.foregroundColor?.scuiColor
                        ?? theme.text.scuiForegroundColor
                        ?? Color.gray
                )
                .frame(width: 28, alignment: .trailing)
        )
    }
}

struct TaskListView: View {
    let isTight: Bool
    let items: [RawTaskListItem]
    let index: Int

    @Environment(\.markdownTheme) private var theme
    @Environment(\.markdownViewStyles) private var viewStyles
    @Environment(\.markdownListLevel) private var listLevel

    var body: some View {
        let label = AnyView(listBody)
        if let style = viewStyles.listStyle {
            style.makeBody(
                configuration: BlockConfiguration(
                    label: label,
                    content: MarkdownContent(
                        block: .taskList(isTight: isTight, items: items)
                    )
                )
            )
            .markdownBlockPadding(theme.listSpacing)
        } else {
            listBody
                .markdownBlockPadding(theme.listSpacing)
        }
    }

    private var listBody: some View {
        VStack(alignment: .leading, spacing: isTight ? 2 : 8) {
            ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                ListItemRow(
                    markerView: taskMarker(isCompleted: item.isCompleted),
                    itemIndex: idx,
                    children: item.children
                )
            }
        }
        .environment(\.markdownListLevel, listLevel + 1)
    }

    private func taskMarker(isCompleted: Bool) -> AnyView {
        let configuration = TaskListMarkerConfiguration(isCompleted: isCompleted)
        if let style = viewStyles.taskListMarkerStyle {
            return style.makeBody(configuration: configuration)
        }
        let marker = isCompleted ? theme.taskCheckedMarker : theme.taskUncheckedMarker
        let color =
            (isCompleted
                ? theme.taskListMarker.checkedColor?.scuiColor
                : theme.taskListMarker.uncheckedColor?.scuiColor)
            ?? theme.text.scuiForegroundColor
            ?? Color.gray
        return AnyView(
            Text(marker)
                .foregroundColor(color)
                .frame(width: 24, alignment: .trailing)
        )
    }
}

struct ListItemRow: View {
    let markerView: AnyView
    let itemIndex: Int
    let children: [BlockNode]

    @Environment(\.markdownTheme) private var theme
    @Environment(\.markdownViewStyles) private var viewStyles

    var body: some View {
        let label = AnyView(rowBody)

        if let style = viewStyles.listItemStyle {
            style.makeBody(
                configuration: BlockConfiguration(
                    label: label,
                    content: MarkdownContent(blocks: children)
                )
            )
            .markdownBlockPadding(theme.listItemSpacing)
        } else {
            rowBody
                .markdownBlockPadding(theme.listItemSpacing)
        }
    }

    private var rowBody: some View {
        HStack(alignment: .top, spacing: 8) {
            markerView
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(children.enumerated()), id: \.offset) { idx, child in
                    BlockNodeView(block: child, index: idx)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Table

struct TableBlockView: View {
    let alignments: [RawTableColumnAlignment]
    let rows: [RawTableRow]
    let index: Int

    @Environment(\.markdownTheme) private var theme
    @Environment(\.markdownViewStyles) private var viewStyles

    var body: some View {
        let label = AnyView(tableBody)
        if let style = viewStyles.tableStyle {
            style.makeBody(
                configuration: BlockConfiguration(
                    label: label,
                    content: MarkdownContent(
                        block: .table(columnAlignments: alignments, rows: rows)
                    )
                )
            )
            .markdownBlockPadding(theme.tableSpacing)
        } else {
            tableBody
                .markdownBlockPadding(theme.tableSpacing)
        }
    }

    private var tableBody: some View {
        let border = theme.tableBorderColor
        let borderWidth = max(1, Int(theme.table.borderWidth.rounded()))
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { rowIndex, row in
                HStack(alignment: .top, spacing: 0) {
                    ForEach(Array(row.cells.enumerated()), id: \.offset) { colIndex, cell in
                        tableCell(row: rowIndex, column: colIndex, cell: cell)
                        if colIndex < row.cells.count - 1 {
                            border.frame(width: borderWidth)
                        }
                    }
                }
                .background(rowBackground(rowIndex))
                if rowIndex < rows.count - 1 {
                    border.frame(height: borderWidth)
                }
            }
        }
        // Outer frame: inner fill + outer border via layered backgrounds.
        .background(Color.clear)
        .padding(borderWidth)
        .background(border)
    }

    private func tableCell(row: Int, column: Int, cell: RawTableCell) -> AnyView {
        let isHeader = row == 0
        let base = isHeader
            ? TextAttributes(fontProperties: FontProperties(weight: .semibold))
            : TextAttributes()
        let pad = theme.table.cellPadding.scuiPoints(relativeTo: theme.baseFontProperties)
        let alignment = columnAlignment(column)
        let cellContent = InlineTextView(inlines: cell.content, baseAttributes: base)
            .padding(EdgeInsets(top: pad, bottom: pad, leading: pad + 4, trailing: pad + 4))
            .frame(maxWidth: .infinity, alignment: alignment)
        let label = AnyView(cellContent)

        if let style = viewStyles.tableCellStyle {
            return AnyView(
                style.makeBody(
                    configuration: TableCellConfiguration(
                        row: row,
                        column: column,
                        label: label,
                        alignment: alignments[safe: column] ?? .none
                    )
                )
                .frame(minWidth: 60, maxWidth: .infinity, alignment: alignment)
            )
        }
        return AnyView(
            cellContent
                .frame(minWidth: 60, maxWidth: .infinity, alignment: alignment)
        )
    }

    private func columnAlignment(_ column: Int) -> Alignment {
        switch alignments[safe: column] ?? .none {
        case .none, .left: return .leading
        case .center: return .center
        case .right: return .trailing
        }
    }

    private func rowBackground(_ row: Int) -> Color {
        if row == 0 { return theme.tableHeaderBackground }
        if let alt = theme.table.alternateRowBackground?.scuiColor, row % 2 == 0 {
            return alt
        }
        return theme.table.rowBackground?.scuiColor ?? Color.clear
    }
}

// MARK: - Thematic break

struct ThematicBreakView: View {
    let index: Int

    @Environment(\.markdownTheme) private var theme
    @Environment(\.markdownViewStyles) private var viewStyles

    var body: some View {
        if let style = viewStyles.thematicBreakStyle {
            style.makeBody(configuration: ())
                .markdownBlockPadding(theme.thematicBreakSpacing)
        } else {
            theme.thematicBreakColor
                .frame(height: max(1, Int(theme.thematicBreak.borderWidth.rounded())))
                .frame(maxWidth: .infinity)
                .markdownBlockPadding(theme.thematicBreakSpacing)
        }
    }
}

// MARK: - Helpers

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
