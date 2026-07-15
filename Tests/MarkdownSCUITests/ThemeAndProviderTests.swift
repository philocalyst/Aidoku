//
//  ThemeAndProviderTests.swift
//  MarkdownSCUITests
//

import XCTest

@testable import MarkdownSCUI

final class ThemeAndProviderTests: XCTestCase {
    func testBasicAndGitHubThemesDiffer() {
        let basic = MarkdownTheme.basic
        let gitHub = MarkdownTheme.gitHub
        XCTAssertEqual(basic.code.fontProperties.familyVariant, .monospaced)
        XCTAssertNotEqual(basic.link.foregroundColor, gitHub.link.foregroundColor)
        XCTAssertNotNil(gitHub.codeBlock.backgroundColor)
        XCTAssertNotEqual(basic.codeBlock.backgroundColor, gitHub.codeBlock.backgroundColor)
    }

    func testThemeFluentOverrides() {
        var theme = MarkdownTheme.basic
        theme = theme.code(
            TextAttributes(
                fontProperties: FontProperties(familyVariant: .monospaced, scale: 0.5),
                foregroundColor: .purple
            )
        )
        XCTAssertEqual(theme.code.fontProperties.scale, 0.5, accuracy: 0.001)
        XCTAssertEqual(theme.code.foregroundColor, .purple)
    }

    func testTextAttributesMerge() {
        let a = TextAttributes(
            fontProperties: FontProperties(style: .italic),
            foregroundColor: .red
        )
        let b = TextAttributes(
            fontProperties: FontProperties(familyVariant: .monospaced, weight: .bold)
        )
        let m = a.merging(b)
        XCTAssertTrue(m.isItalic)
        XCTAssertTrue(m.isMonospaced)
        XCTAssertEqual(m.fontProperties.weight, .bold)
        XCTAssertEqual(m.foregroundColor, .red)
    }

    func testInlineRunBuilderAppliesTheme() {
        let theme = MarkdownTheme.gitHub
        let runs = InlineRunBuilder.runs(
            from: [
                .text("a"),
                .strong(children: [.text("b")]),
                .code("c"),
                .link(destination: "https://x.test", children: [.text("d")]),
            ],
            theme: theme,
            softBreakMode: .space
        )
        XCTAssertEqual(runs.count, 4)
        XCTAssertEqual(runs[0].text, "a")
        XCTAssertTrue(runs[1].attributes.hasStrongWeight)
        XCTAssertTrue(runs[2].attributes.isMonospaced)
        XCTAssertNotNil(runs[3].linkURL)
    }

    func testPlainTextHighlighter() {
        let runs = PlainTextCodeSyntaxHighlighter().highlightCode("let x = 1", language: "swift")
        XCTAssertEqual(runs.count, 1)
        XCTAssertEqual(runs[0].text, "let x = 1")
        XCTAssertTrue(runs[0].attributes.isMonospaced)
    }

    func testKeywordHighlighter() {
        let runs = BasicKeywordCodeSyntaxHighlighter().highlightCode(
            "let x = \"hi\" // c",
            language: "swift"
        )
        XCTAssertTrue(runs.count >= 3)
        let joined = runs.map(\.text).joined()
        XCTAssertTrue(joined.contains("let"))
        XCTAssertTrue(joined.contains("\"hi\""))
    }

    func testLocalFileImageProviderInit() {
        let provider = LocalFileImageProvider(rootDirectory: URL(fileURLWithPath: "/tmp"))
        XCTAssertEqual(provider.rootDirectory?.path, "/tmp")
        let inline = LocalFileInlineImageProvider(rootDirectory: URL(fileURLWithPath: "/tmp"))
        XCTAssertEqual(inline.rootDirectory?.path, "/tmp")
    }

    func testResolveLocalURL() {
        let root = URL(fileURLWithPath: "/docs")
        let relative = URL(string: "img/a.png")!
        let resolved = resolveLocalURL(relative, root: root)
        XCTAssertTrue(resolved.path.contains("docs"))
        XCTAssertTrue(resolved.path.contains("img/a.png") || resolved.path.hasSuffix("a.png"))
    }

    func testMarkdownContentFromStringEqualsBlocks() {
        let s = MarkdownContent("# Hi")
        let b = MarkdownContent(blocks: [.heading(level: 1, content: [.text("Hi")])])
        XCTAssertEqual(s.blocks.count, b.blocks.count)
        XCTAssertEqual(s.blocks[0].kindName, "heading1")
    }

    func testBlockKindNames() {
        XCTAssertEqual(BlockNode.thematicBreak.kindName, "thematicBreak")
        XCTAssertEqual(BlockNode.paragraph(content: []).kindName, "paragraph")
        XCTAssertEqual(InlineNode.softBreak.kindName, "softBreak")
    }

    func testHeadingLevelsInTheme() {
        let theme = MarkdownTheme.gitHub
        for level in 1...6 {
            let attrs = theme.headingFont(level: level)
            XCTAssertTrue(
                attrs.fontProperties.scale != 1
                    || attrs.fontProperties.weight.value >= 600
                    || attrs.foregroundColor != nil
            )
            _ = theme.headingSpacing(level: level)
        }
    }

    func testBuiltInThemesAndViewStyles() {
        XCTAssertEqual(MarkdownTheme.docC.link.foregroundColor, RGBAColor(hex: 0x0066CC))
        XCTAssertEqual(MarkdownTheme.gitHub.link.foregroundColor, RGBAColor(hex: 0x2C65CF))
        XCTAssertEqual(MarkdownTheme.basic.h3.fontProperties.scale, 1.17, accuracy: 0.001)
        _ = MarkdownViewStyles.basic
        _ = MarkdownViewStyles.gitHub
        _ = MarkdownViewStyles.docC
    }

    func testNumberedMarkerNesting() {
        let theme = MarkdownTheme.basic
        XCTAssertEqual(theme.numberedMarker(index: 1, level: 0), "1.")
        XCTAssertEqual(theme.numberedMarker(index: 1, level: 1), "a.")
        XCTAssertEqual(theme.numberedMarker(index: 1, level: 2), "i.")
    }

    func testTableColumnAlignmentValues() {
        XCTAssertEqual(RawTableColumnAlignment.left.rawValue, "l")
        XCTAssertEqual(RawTableColumnAlignment.center.rawValue, "c")
        XCTAssertEqual(RawTableColumnAlignment.right.rawValue, "r")
        XCTAssertEqual(RawTableColumnAlignment.none.rawValue, "\0")
    }
}
