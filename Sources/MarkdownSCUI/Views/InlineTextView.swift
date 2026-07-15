//
//  InlineTextView.swift
//  MarkdownSCUI
//
//  Run-based inline text rendering (no AttributedString).
//

import Foundation
import MarkdownCore
import SwiftCrossUI

/// Renders a sequence of inline nodes as styled `Text` runs / link buttons.
struct InlineTextView: View {
    let inlines: [InlineNode]
    var baseAttributes: TextAttributes = TextAttributes()

    @Environment(\.markdownTheme) private var theme
    @Environment(\.markdownSoftBreakMode) private var softBreakMode
    @Environment(\.markdownTextStyleOverride) private var textStyleOverride
    @Environment(\.markdownOpenURL) private var markdownOpenURL
    @Environment(\.openURL) private var openURL
    @Environment(\.markdownBaseURL) private var baseURL

    var body: some View {
        // Environment soft-break wins; otherwise use the theme's default mode.
        let mode = softBreakMode
        let runs = InlineRunBuilder.runs(
            from: inlines,
            theme: theme,
            softBreakMode: mode,
            base: baseAttributes,
            textStyleOverride: textStyleOverride
        )
        // Flow as wrapping-friendly vertical groups of horizontal runs split by hard breaks.
        let lines = splitLines(runs)
        VStack(alignment: .leading, spacing: 2) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, lineRuns in
                HStack(spacing: 0) {
                    ForEach(lineRuns) { run in
                        runView(run)
                    }
                }
            }
        }
    }

    /// Renders a single styled run. Avoid `@ViewBuilder` here: SCUI's builder
    /// wraps singles in `TupleView1` and mishandles multi-`let` + `if` chains
    /// (empty branches collapse to `()` which cannot conform to `View`).
    private func runView(_ run: TextRun) -> AnyView {
        let font = run.attributes.resolvedFont()
        let color = run.attributes.scuiForegroundColor
        // SCUI `Text` has no strikethrough paint; use a readable Unicode approximation
        // only for short runs, otherwise leave the text intact (style still tagged in dumps).
        let display: String = {
            if run.attributes.isStrikethrough, run.text.count <= 64 {
                return run.text.unicodeScalars.map { "\($0)\u{0336}" }.joined()
            }
            return run.text
        }()

        if let url = run.linkURL {
            let resolved = resolveURL(url)
            // SCUI `Button` requires `@MainActor @Sendable` actions — capture
            // Sendable handlers only (no `self` / non-Sendable `OpenURLAction`).
            let customOpen = markdownOpenURL
            let systemOpen = SendableOpenURL(openURL)
            return AnyView(
                Button(display) {
                    if let customOpen {
                        customOpen(resolved)
                    } else {
                        systemOpen(resolved)
                    }
                }
                .font(font)
                .foregroundColor(color ?? theme.linkColor)
            )
        } else if let color {
            return AnyView(
                Text(display)
                    .font(font)
                    .foregroundColor(color)
            )
        } else {
            return AnyView(
                Text(display)
                    .font(font)
            )
        }
    }

    private func splitLines(_ runs: [TextRun]) -> [[TextRun]] {
        var lines: [[TextRun]] = [[]]
        var id = 0
        for run in runs {
            if run.text == "\n" {
                lines.append([])
                continue
            }
            let parts = run.text.split(separator: "\n", omittingEmptySubsequences: false)
            for (idx, part) in parts.enumerated() {
                if idx > 0 { lines.append([]) }
                if !part.isEmpty {
                    lines[lines.count - 1].append(
                        TextRun(
                            id: id,
                            text: String(part),
                            attributes: run.attributes,
                            linkURL: run.linkURL,
                            imageSource: run.imageSource
                        )
                    )
                    id += 1
                }
            }
        }
        if lines.last?.isEmpty == true, lines.count > 1 {
            lines.removeLast()
        }
        return lines
    }

    private func resolveURL(_ url: URL) -> URL {
        if url.scheme != nil { return url }
        if let baseURL {
            return URL(string: url.relativeString, relativeTo: baseURL)?.absoluteURL ?? url
        }
        return url
    }
}

/// Boxes SCUI's non-Sendable ``OpenURLAction`` for use in `@Sendable` button actions.
private struct SendableOpenURL: @unchecked Sendable {
    private let action: OpenURLAction

    init(_ action: OpenURLAction) {
        self.action = action
    }

    @MainActor
    func callAsFunction(_ url: URL) {
        action(url)
    }
}

/// Renders pre-built text runs (e.g. from a syntax highlighter).
struct TextRunsView: View {
    let runs: [TextRun]
    var basePointSize: Double = 14

    var body: some View {
        // Preserve newlines by splitting into lines.
        let lines = split(runs)
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                HStack(spacing: 0) {
                    ForEach(line) { run in
                        // Keep each run a single expression so SCUI ViewBuilder
                        // never sees empty `if` arms that type as `()`.
                        runText(run)
                    }
                }
            }
        }
    }

    private func runText(_ run: TextRun) -> AnyView {
        let font = run.attributes.resolvedFont(basePointSize: basePointSize)
        if let color = run.attributes.scuiForegroundColor {
            return AnyView(Text(run.text).font(font).foregroundColor(color))
        }
        return AnyView(Text(run.text).font(font))
    }

    private func split(_ runs: [TextRun]) -> [[TextRun]] {
        var lines: [[TextRun]] = [[]]
        var id = 0
        for run in runs {
            let parts = run.text.split(separator: "\n", omittingEmptySubsequences: false)
            for (idx, part) in parts.enumerated() {
                if idx > 0 { lines.append([]) }
                lines[lines.count - 1].append(
                    TextRun(
                        id: id,
                        text: String(part),
                        attributes: run.attributes,
                        linkURL: run.linkURL,
                        imageSource: run.imageSource
                    )
                )
                id += 1
            }
        }
        return lines
    }
}
