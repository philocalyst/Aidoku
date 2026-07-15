//
//  MarkdownViewAPITests.swift
//  MarkdownSCUITests
//
//  Exercises Markdown view initializers and modifier surface without a backend.
//

import XCTest

@testable import MarkdownSCUI

final class MarkdownViewAPITests: XCTestCase {
    func testStringInitializer() {
        let view = Markdown("# Hello")
        XCTAssertEqual(view.markdownContent.blocks.count, 1)
        XCTAssertTrue(view.structureDump.contains("heading1"))
    }

    func testContentInitializer() {
        let content = MarkdownContent("**x**")
        let view = Markdown(content)
        XCTAssertEqual(view.markdownContent, content)
    }

    func testBuilderInitializer() {
        let view = Markdown {
            """
            ## From string
            """
            Paragraph {
                "and "
                Strong("DSL")
            }
        }
        XCTAssertGreaterThanOrEqual(view.markdownContent.blocks.count, 2)
    }

    func testBaseURLsStoredInContentPath() {
        let base = URL(string: "https://example.com/docs/")!
        let view = Markdown("[a](page)", baseURL: base, imageBaseURL: base)
        guard case .paragraph(let inlines) = view.markdownContent.blocks.first,
            case .link(let dest, _) = inlines.first
        else {
            return XCTFail("expected link")
        }
        XCTAssertEqual(dest, "page")
    }

    func testOpenURLActionType() {
        let action = MarkdownOpenURLAction { _ in }
        XCTAssertNotNil(action)
    }

    func testSoftBreakModeEnum() {
        XCTAssertNotEqual(SoftBreak.Mode.space, SoftBreak.Mode.lineBreak)
    }

    func testAnyImageProviderTypeErasure() {
        let any = AnyMarkdownImageProvider(DefaultImageProvider())
        _ = any
        let inline = AnyMarkdownInlineImageProvider(DefaultInlineImageProvider())
        _ = inline
    }

    func testAnyHighlighter() {
        let any = AnyCodeSyntaxHighlighter(.plainText)
        let runs = any.highlightCode("x", language: nil)
        XCTAssertEqual(runs.first?.text, "x")
    }

    func testMarkerConfigurations() {
        let config = ListMarkerConfiguration(listLevel: 1, itemNumber: 2)
        XCTAssertEqual(config.itemNumber, 2)
        let task = TaskListMarkerConfiguration(isCompleted: true)
        XCTAssertTrue(task.isCompleted)
    }

    func testProvidersStaticMembers() {
        let _: DefaultImageProvider = .default
        let _: LocalFileImageProvider = .localFile
        let _: DefaultInlineImageProvider = .default
        let _: PlainTextCodeSyntaxHighlighter = .plainText
        let _: BasicKeywordCodeSyntaxHighlighter = .basicKeywords
    }
}
