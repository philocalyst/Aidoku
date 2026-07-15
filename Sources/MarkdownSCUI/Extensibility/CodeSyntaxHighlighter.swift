//
//  CodeSyntaxHighlighter.swift
//  MarkdownSCUI
//

import MarkdownCore
import SwiftCrossUI

/// Provides syntax highlighting for fenced code blocks.
///
/// Returns a sequence of styled text runs (MarkdownUI returns `AttributedString`;
/// SCUI has no attributed-string text API, so runs are the portable equivalent).
///
/// Built-ins:
/// - ``PlainTextCodeSyntaxHighlighter`` / `.plainText`
/// - ``BasicKeywordCodeSyntaxHighlighter`` / `.basicKeywords`
public protocol CodeSyntaxHighlighter: Sendable {
    /// Highlight `code`, optionally informed by a fence language tag.
    func highlightCode(_ code: String, language: String?) -> [TextRun]
}

/// A highlighter that returns a single unstyled run.
public struct PlainTextCodeSyntaxHighlighter: CodeSyntaxHighlighter, Sendable {
    public init() {}

    public func highlightCode(_ code: String, language: String?) -> [TextRun] {
        [
            TextRun(
                id: 0,
                text: code,
                attributes: TextAttributes(
                    fontProperties: FontProperties(familyVariant: .monospaced)
                )
            ),
        ]
    }
}

extension CodeSyntaxHighlighter where Self == PlainTextCodeSyntaxHighlighter {
    public static var plainText: Self { PlainTextCodeSyntaxHighlighter() }
}

/// Type-erased highlighter.
public struct AnyCodeSyntaxHighlighter: CodeSyntaxHighlighter, @unchecked Sendable {
    private let _highlight: (String, String?) -> [TextRun]

    public init<H: CodeSyntaxHighlighter>(_ highlighter: H) {
        self._highlight = { code, language in highlighter.highlightCode(code, language: language) }
    }

    public func highlightCode(_ code: String, language: String?) -> [TextRun] {
        _highlight(code, language)
    }
}

/// A simple keyword-based highlighter for common languages (Swift, JSON, etc.).
public struct BasicKeywordCodeSyntaxHighlighter: CodeSyntaxHighlighter, Sendable {
    public var keywordColor: RGBAColor
    public var stringColor: RGBAColor
    public var commentColor: RGBAColor

    public init(
        keywordColor: RGBAColor = .purple,
        stringColor: RGBAColor = .red,
        commentColor: RGBAColor = .green
    ) {
        self.keywordColor = keywordColor
        self.stringColor = stringColor
        self.commentColor = commentColor
    }

    public func highlightCode(_ code: String, language: String?) -> [TextRun] {
        let keywords: Set<String>
        switch language?.lowercased() {
        case "swift":
            keywords = [
                "import", "struct", "class", "enum", "func", "var", "let", "return", "if", "else",
                "guard", "switch", "case", "for", "while", "in", "public", "private", "internal",
                "static", "protocol", "extension", "true", "false", "nil", "self", "Self", "async",
                "await", "throws", "try", "catch", "associatedtype", "typealias", "some", "any",
            ]
        case "json":
            keywords = ["true", "false", "null"]
        default:
            keywords = [
                "if", "else", "for", "while", "return", "function", "var", "let", "const", "class",
                "true", "false", "null", "nil",
            ]
        }

        var runs: [TextRun] = []
        var id = 0
        var current = ""
        var i = code.startIndex

        func mono(_ color: RGBAColor? = nil) -> TextAttributes {
            TextAttributes(
                fontProperties: FontProperties(familyVariant: .monospaced),
                foregroundColor: color
            )
        }

        func flush(_ text: String, attrs: TextAttributes) {
            guard !text.isEmpty else { return }
            runs.append(TextRun(id: id, text: text, attributes: attrs))
            id += 1
        }

        let base = mono()

        while i < code.endIndex {
            // line comment
            if code[i...].hasPrefix("//") {
                flush(current, attrs: base)
                current = ""
                if let end = code[i...].firstIndex(of: "\n") {
                    flush(String(code[i...end]), attrs: mono(commentColor))
                    i = code.index(after: end)
                } else {
                    flush(String(code[i...]), attrs: mono(commentColor))
                    break
                }
                continue
            }

            // string
            if code[i] == "\"" {
                flush(current, attrs: base)
                current = ""
                var j = code.index(after: i)
                var s = "\""
                while j < code.endIndex {
                    s.append(code[j])
                    if code[j] == "\\" {
                        j = code.index(after: j)
                        if j < code.endIndex {
                            s.append(code[j])
                            j = code.index(after: j)
                        }
                        continue
                    }
                    if code[j] == "\"" {
                        j = code.index(after: j)
                        break
                    }
                    j = code.index(after: j)
                }
                flush(s, attrs: mono(stringColor))
                i = j
                continue
            }

            // word
            if code[i].isLetter || code[i] == "_" {
                flush(current, attrs: base)
                current = ""
                var j = i
                while j < code.endIndex, code[j].isLetter || code[j].isNumber || code[j] == "_" {
                    j = code.index(after: j)
                }
                let word = String(code[i..<j])
                if keywords.contains(word) {
                    flush(word, attrs: mono(keywordColor))
                } else {
                    flush(word, attrs: base)
                }
                i = j
                continue
            }

            current.append(code[i])
            i = code.index(after: i)
        }
        flush(current, attrs: base)
        return runs.isEmpty ? [TextRun(id: 0, text: code, attributes: base)] : runs
    }
}

extension CodeSyntaxHighlighter where Self == BasicKeywordCodeSyntaxHighlighter {
    public static var basicKeywords: Self { BasicKeywordCodeSyntaxHighlighter() }
}
