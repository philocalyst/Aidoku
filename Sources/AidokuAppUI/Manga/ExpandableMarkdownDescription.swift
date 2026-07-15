//
//  ExpandableMarkdownDescription.swift
//  AidokuAppUI
//

import Foundation
import MarkdownSCUI
import SwiftCrossUI

/// Expandable description block rendered with ``MarkdownSCUI/Markdown``.
///
/// Collapsed mode shows the first few non-empty lines (matching classic Aidoku
/// `ExpandableTextView` behavior). Expanded mode shows the full GFM document.
public struct ExpandableMarkdownDescription: View {
    public var markdown: String
    public var lineLimitCollapsed: Int
    public var theme: MarkdownTheme

    @State private var expanded = false
    @Environment(\.aidokuTheme) private var appTheme

    public init(
        markdown: String,
        lineLimitCollapsed: Int = 4,
        theme: MarkdownTheme = ExpandableMarkdownDescription.descriptionTheme
    ) {
        self.markdown = markdown
        self.lineLimitCollapsed = lineLimitCollapsed
        self.theme = theme
    }

    /// Compact body-style theme used for manga descriptions.
    public static var descriptionTheme: MarkdownTheme {
        var theme = MarkdownTheme.basic
        theme.text = TextAttributes(
            fontProperties: FontProperties(size: 15),
            foregroundColor: RGBAColor(hex: 0x6E6E73)
        )
        theme.paragraph = BlockStyleValues(
            margin: .em(top: 0, bottom: 0.35)
        )
        theme.link.foregroundColor = RGBAColor(hex: 0x007AFF)
        theme.headingMargins = [
            1: .em(top: 0.4, bottom: 0.2),
            2: .em(top: 0.35, bottom: 0.2),
            3: .em(top: 0.3, bottom: 0.15),
            4: .em(top: 0.25, bottom: 0.1),
            5: .em(top: 0.2, bottom: 0.1),
            6: .em(top: 0.2, bottom: 0.1),
        ]
        return theme
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Markdown(displayMarkdown)
                .markdownTheme(theme)
                .frame(maxWidth: .infinity, alignment: .leading)

            if isExpandable {
                Button(expanded ? "Show Less" : "Show More") {
                    expanded.toggle()
                }
                .foregroundColor(appTheme.accent)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Source string passed to ``Markdown`` (truncated when collapsed).
    private var displayMarkdown: String {
        expanded ? markdown : collapsedMarkdown
    }

    /// First non-empty lines up to `lineLimitCollapsed`, stopping at blank lines / `___`.
    private var collapsedMarkdown: String {
        let lines = markdown
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }

        var kept: [String] = []
        for line in lines {
            if line.isEmpty || line.contains("___") { break }
            kept.append(line)
            if kept.count >= lineLimitCollapsed { break }
        }
        if kept.isEmpty {
            // Fall back to a plain-text prefix so empty first lines still preview.
            let plain = MarkdownContent(markdown).renderPlainText()
            if plain.count <= 200 { return plain }
            let idx = plain.index(plain.startIndex, offsetBy: 200, limitedBy: plain.endIndex)
                ?? plain.endIndex
            return String(plain[..<idx]) + "…"
        }
        return kept.joined(separator: "  \n")
    }

    private var isExpandable: Bool {
        if markdown.count > 120 { return true }
        let lines = markdown
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return lines.count > lineLimitCollapsed
    }
}
