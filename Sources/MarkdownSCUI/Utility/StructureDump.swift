//
//  StructureDump.swift
//  MarkdownSCUI
//
//  Structure-dump helpers for render-tree parity tests (no UI backend required).
//

import Foundation
import MarkdownCore

/// A logical render-tree node used for structure parity testing.
public enum RenderTreeNode: Hashable, Sendable {
    case document([RenderTreeNode])
    case block(kind: String, children: [RenderTreeNode])
    case inline(kind: String, text: String?)
    case run(text: String, style: String)
    case marker(String)
}

extension RenderTreeNode {
    /// Indent-formatted dump for snapshot/parity assertions.
    public func dump(indent: Int = 0) -> String {
        let pad = String(repeating: "  ", count: indent)
        switch self {
        case .document(let children):
            let body = children.map { $0.dump(indent: indent + 1) }.joined(separator: "\n")
            return "\(pad)document\n\(body)"
        case .block(let kind, let children):
            if children.isEmpty {
                return "\(pad)block:\(kind)"
            }
            let body = children.map { $0.dump(indent: indent + 1) }.joined(separator: "\n")
            return "\(pad)block:\(kind)\n\(body)"
        case .inline(let kind, let text):
            if let text {
                return "\(pad)inline:\(kind) \(escape(text))"
            }
            return "\(pad)inline:\(kind)"
        case .run(let text, let style):
            return "\(pad)run[\(style)] \(escape(text))"
        case .marker(let text):
            return "\(pad)marker \(escape(text))"
        }
    }

    private func escape(_ s: String) -> String {
        s
            .replacingOccurrences(of: "\n", with: "\\n")
            .replacingOccurrences(of: "\t", with: "\\t")
    }
}

/// Builds a structure dump from `MarkdownContent` for parity tests.
public enum MarkdownStructureDump {
    public static func dump(_ content: MarkdownContent) -> String {
        tree(for: content).dump()
    }

    public static func dump(_ markdown: String) -> String {
        dump(MarkdownContent(markdown))
    }

    public static func tree(for content: MarkdownContent) -> RenderTreeNode {
        .document(content.blocks.map(tree(for:)))
    }

    public static func tree(for block: BlockNode) -> RenderTreeNode {
        switch block {
        case .paragraph(let content):
            return .block(kind: "paragraph", children: content.map(inlineTree))
        case .heading(let level, let content):
            return .block(kind: "heading\(level)", children: content.map(inlineTree))
        case .blockquote(let children):
            return .block(kind: "blockquote", children: children.map(tree(for:)))
        case .codeBlock(let fenceInfo, let content):
            let info = fenceInfo.map { " lang=\($0)" } ?? ""
            return .block(
                kind: "codeBlock\(info)",
                children: [.run(text: content, style: "code")]
            )
        case .htmlBlock(let content):
            return .block(kind: "htmlBlock", children: [.run(text: content, style: "html")])
        case .bulletedList(_, let items):
            return .block(
                kind: "bulletedList",
                children: items.enumerated().map { idx, item in
                    .block(
                        kind: "listItem[\(idx)]",
                        children: [.marker("•")] + item.children.map(tree(for:))
                    )
                }
            )
        case .numberedList(_, let start, let items):
            return .block(
                kind: "numberedList",
                children: items.enumerated().map { idx, item in
                    .block(
                        kind: "listItem[\(idx)]",
                        children: [.marker("\(start + idx).")] + item.children.map(tree(for:))
                    )
                }
            )
        case .taskList(_, let items):
            return .block(
                kind: "taskList",
                children: items.enumerated().map { idx, item in
                    let mark = item.isCompleted ? "[x]" : "[ ]"
                    return .block(
                        kind: "taskItem[\(idx)]",
                        children: [.marker(mark)] + item.children.map(tree(for:))
                    )
                }
            )
        case .table(let alignments, let rows):
            let alignDump = alignments.map { String($0.rawValue) }.joined(separator: ",")
            return .block(
                kind: "table alignments=\(alignDump)",
                children: rows.enumerated().map { r, row in
                    .block(
                        kind: "row[\(r)]",
                        children: row.cells.enumerated().map { c, cell in
                            .block(
                                kind: "cell[\(r),\(c)]",
                                children: cell.content.map(inlineTree)
                            )
                        }
                    )
                }
            )
        case .thematicBreak:
            return .block(kind: "thematicBreak", children: [])
        }
    }

    private static func inlineTree(_ node: InlineNode) -> RenderTreeNode {
        switch node {
        case .text(let s):
            return .inline(kind: "text", text: s)
        case .softBreak:
            return .inline(kind: "softBreak", text: nil)
        case .lineBreak:
            return .inline(kind: "lineBreak", text: nil)
        case .code(let s):
            return .inline(kind: "code", text: s)
        case .html(let s):
            return .inline(kind: "html", text: s)
        case .emphasis(let children):
            return .block(kind: "emphasis", children: children.map(inlineTree))
        case .strong(let children):
            return .block(kind: "strong", children: children.map(inlineTree))
        case .strikethrough(let children):
            return .block(kind: "strikethrough", children: children.map(inlineTree))
        case .link(let destination, let children):
            return .block(
                kind: "link dest=\(destination)",
                children: children.map(inlineTree)
            )
        case .image(let source, let children):
            return .block(
                kind: "image src=\(source)",
                children: children.map(inlineTree)
            )
        }
    }

    /// Dump styled text runs as produced by the render pipeline.
    public static func dumpRuns(
        _ inlines: [InlineNode],
        theme: MarkdownTheme = .basic,
        softBreakMode: SoftBreak.Mode = .space
    ) -> String {
        let runs = InlineRunBuilder.runs(
            from: inlines,
            theme: theme,
            softBreakMode: softBreakMode
        )
        return runs.map { run in
            var style: [String] = []
            if run.attributes.isMonospaced { style.append("mono") }
            if run.attributes.isItalic { style.append("italic") }
            if run.attributes.hasStrongWeight { style.append("strong") }
            if run.attributes.isStrikethrough { style.append("strike") }
            if run.linkURL != nil { style.append("link") }
            if run.imageSource != nil { style.append("image") }
            let tag = style.isEmpty ? "plain" : style.joined(separator: "+")
            return "run[\(tag)] \(run.text.replacingOccurrences(of: "\n", with: "\\n"))"
        }.joined(separator: "\n")
    }
}
