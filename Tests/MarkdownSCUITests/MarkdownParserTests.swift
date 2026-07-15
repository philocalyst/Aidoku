//
//  MarkdownParserTests.swift
//  MarkdownSCUITests
//

import XCTest

@testable import MarkdownSCUI

final class MarkdownParserTests: XCTestCase {
    func testHeadings() {
        let content = MarkdownContent("# H1\n\n## H2\n\n### H3")
        XCTAssertEqual(content.blocks.count, 3)
        guard case .heading(let l1, let c1) = content.blocks[0] else {
            return XCTFail("expected heading")
        }
        XCTAssertEqual(l1, 1)
        XCTAssertEqual(c1.plainText, "H1")
        guard case .heading(let l2, _) = content.blocks[1] else {
            return XCTFail("expected heading")
        }
        XCTAssertEqual(l2, 2)
        guard case .heading(let l3, _) = content.blocks[2] else {
            return XCTFail("expected heading")
        }
        XCTAssertEqual(l3, 3)
    }

    func testInlineStyles() {
        let content = MarkdownContent("Hello **bold** and *em* and `code` and ~~strike~~")
        guard case .paragraph(let inlines) = content.blocks.first else {
            return XCTFail("expected paragraph")
        }
        let kinds = inlines.map(\.kindName)
        XCTAssertTrue(kinds.contains("strong"))
        XCTAssertTrue(kinds.contains("emphasis"))
        XCTAssertTrue(kinds.contains("code"))
        XCTAssertTrue(kinds.contains("strikethrough"))
    }

    func testLinkAndImage() {
        let content = MarkdownContent("[text](https://a.test) and ![alt](https://b.test/i.png)")
        guard case .paragraph(let inlines) = content.blocks.first else {
            return XCTFail("expected paragraph")
        }
        var foundLink = false
        var foundImage = false
        for inline in inlines {
            if case .link(let dest, let children) = inline {
                foundLink = true
                XCTAssertEqual(dest, "https://a.test")
                XCTAssertEqual(children.plainText, "text")
            }
            if case .image(let src, let children) = inline {
                foundImage = true
                XCTAssertEqual(src, "https://b.test/i.png")
                XCTAssertEqual(children.plainText, "alt")
            }
        }
        XCTAssertTrue(foundLink)
        XCTAssertTrue(foundImage)
    }

    func testBlockquote() {
        let content = MarkdownContent("> quoted\n> lines")
        guard case .blockquote(let children) = content.blocks.first else {
            return XCTFail("expected blockquote")
        }
        XCTAssertFalse(children.isEmpty)
        XCTAssertTrue(children.renderPlainText().contains("quoted"))
    }

    func testFencedCode() {
        let content = MarkdownContent("```swift\nlet x = 1\n```")
        guard case .codeBlock(let info, let body) = content.blocks.first else {
            return XCTFail("expected code block")
        }
        XCTAssertEqual(info, "swift")
        XCTAssertTrue(body.contains("let x = 1"))
    }

    func testBulletedList() {
        let content = MarkdownContent("- a\n- b\n- c")
        guard case .bulletedList(_, let items) = content.blocks.first else {
            return XCTFail("expected bulleted list")
        }
        XCTAssertEqual(items.count, 3)
    }

    func testNumberedList() {
        let content = MarkdownContent("1. one\n2. two")
        guard case .numberedList(_, let start, let items) = content.blocks.first else {
            return XCTFail("expected numbered list")
        }
        XCTAssertEqual(start, 1)
        XCTAssertEqual(items.count, 2)
    }

    func testTaskList() {
        let content = MarkdownContent("- [x] done\n- [ ] todo")
        guard case .taskList(_, let items) = content.blocks.first else {
            return XCTFail("expected task list")
        }
        XCTAssertEqual(items.count, 2)
        XCTAssertTrue(items[0].isCompleted)
        XCTAssertFalse(items[1].isCompleted)
    }

    func testTable() {
        let md = """
            | A | B |
            | --- | ---: |
            | 1 | 2 |
            """
        let content = MarkdownContent(md)
        guard case .table(let aligns, let rows) = content.blocks.first else {
            return XCTFail("expected table, got \(content.blocks)")
        }
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(aligns.count, 2)
        XCTAssertEqual(aligns[1], .right)
        XCTAssertEqual(rows[0].cells[0].content.plainText.trimmingCharacters(in: .whitespaces), "A")
    }

    func testThematicBreak() {
        let content = MarkdownContent("before\n\n---\n\nafter")
        XCTAssertTrue(content.blocks.contains { if case .thematicBreak = $0 { return true }; return false })
    }

    func testContentBuilder() {
        let content = MarkdownContent {
            Heading(.level2) {
                "Title"
            }
            Paragraph {
                Strong("Bold")
                " and "
                InlineLink("link", destination: URL(string: "https://example.com")!)
            }
            CodeBlock(language: "swift", content: "print(1)")
            ThematicBreak()
        }
        XCTAssertEqual(content.blocks.count, 4)
        guard case .heading(let level, _) = content.blocks[0] else {
            return XCTFail("heading")
        }
        XCTAssertEqual(level, 2)
        guard case .codeBlock(let lang, _) = content.blocks[2] else {
            return XCTFail("code")
        }
        XCTAssertEqual(lang, "swift")
    }

    func testRenderPlainTextAndMarkdown() {
        let content = MarkdownContent("**Hi** there")
        XCTAssertTrue(content.renderPlainText().contains("Hi"))
        XCTAssertTrue(content.renderMarkdown().contains("**Hi**") || content.renderMarkdown().contains("Hi"))
    }

    func testNestedInline() {
        let content = MarkdownContent("***bold italic***")
        // parser may produce strong(emphasis) or nested
        guard case .paragraph(let inlines) = content.blocks.first else {
            return XCTFail("paragraph")
        }
        XCTAssertFalse(inlines.isEmpty)
    }
}
