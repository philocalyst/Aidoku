//
//  InlineRunBuilder.swift
//  MarkdownSCUI
//
//  Flattens InlineNode trees into styled TextRun sequences (no AttributedString).
//

import Foundation
import MarkdownCore
import SwiftCrossUI

public enum InlineRunBuilder {
    public static func runs(
        from inlines: [InlineNode],
        theme: MarkdownTheme,
        softBreakMode: SoftBreak.Mode,
        base: TextAttributes = TextAttributes(),
        textStyleOverride: TextAttributes? = nil
    ) -> [TextRun] {
        var result: [TextRun] = []
        var nextID = 0
        let ambient = textStyleOverride.map { base.merging($0) } ?? base.merging(theme.text)

        func visit(_ nodes: [InlineNode], attrs: TextAttributes, linkURL: URL?) {
            for node in nodes {
                switch node {
                case .text(let string):
                    guard !string.isEmpty else { continue }
                    result.append(
                        TextRun(id: nextID, text: string, attributes: attrs, linkURL: linkURL)
                    )
                    nextID += 1

                case .softBreak:
                    let text = softBreakMode == .space ? " " : "\n"
                    result.append(
                        TextRun(id: nextID, text: text, attributes: attrs, linkURL: linkURL)
                    )
                    nextID += 1

                case .lineBreak:
                    result.append(
                        TextRun(id: nextID, text: "\n", attributes: attrs, linkURL: linkURL)
                    )
                    nextID += 1

                case .code(let string):
                    let codeAttrs = attrs.merging(theme.code)
                    result.append(
                        TextRun(id: nextID, text: string, attributes: codeAttrs, linkURL: linkURL)
                    )
                    nextID += 1

                case .html(let string):
                    result.append(
                        TextRun(id: nextID, text: string, attributes: attrs, linkURL: linkURL)
                    )
                    nextID += 1

                case .emphasis(let children):
                    visit(children, attrs: attrs.merging(theme.emphasis), linkURL: linkURL)

                case .strong(let children):
                    visit(children, attrs: attrs.merging(theme.strong), linkURL: linkURL)

                case .strikethrough(let children):
                    visit(children, attrs: attrs.merging(theme.strikethrough), linkURL: linkURL)

                case .link(let destination, let children):
                    var linkAttrs = attrs.merging(theme.link)
                    if linkAttrs.foregroundColor == nil {
                        linkAttrs.foregroundColor = theme.link.foregroundColor
                            ?? RGBAColor(hex: 0x007AFF)
                    }
                    visit(children, attrs: linkAttrs, linkURL: URL(string: destination) ?? linkURL)

                case .image(let source, let children):
                    // Inline images: textual placeholder with source retained so renderers /
                    // dumps can resolve media. Sole-image paragraphs use MarkdownImageProvider.
                    let alt = children.plainText
                    let placeholder = alt.isEmpty ? "[image]" : "[\(alt)]"
                    result.append(
                        TextRun(
                            id: nextID,
                            text: placeholder,
                            attributes: attrs,
                            linkURL: linkURL,
                            imageSource: source
                        )
                    )
                    nextID += 1
                }
            }
        }

        visit(inlines, attrs: ambient, linkURL: nil)
        return result
    }
}
