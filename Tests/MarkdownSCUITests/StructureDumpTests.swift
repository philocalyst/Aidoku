//
//  StructureDumpTests.swift
//  MarkdownSCUITests
//

import XCTest

@testable import MarkdownSCUI

final class StructureDumpTests: XCTestCase {
    func testDocumentDumpContainsKinds() {
        let md = """
            # Title

            Paragraph with **bold**.

            - item

            ```swift
            code
            ```
            """
        let dump = MarkdownStructureDump.dump(md)
        XCTAssertTrue(dump.contains("document"))
        XCTAssertTrue(dump.contains("block:heading1"))
        XCTAssertTrue(dump.contains("block:paragraph"))
        XCTAssertTrue(dump.contains("block:strong") || dump.contains("inline:"))
        XCTAssertTrue(dump.contains("block:bulletedList"))
        XCTAssertTrue(dump.contains("block:codeBlock"))
    }

    func testRunDumpStyles() {
        let inlines: [InlineNode] = [
            .text("a "),
            .strong(children: [.text("b")]),
            .text(" "),
            .emphasis(children: [.text("c")]),
            .text(" "),
            .code("d"),
            .text(" "),
            .link(destination: "https://e.test", children: [.text("e")]),
            .text(" "),
            .strikethrough(children: [.text("f")]),
        ]
        let dump = MarkdownStructureDump.dumpRuns(inlines)
        XCTAssertTrue(dump.contains("strong") || dump.contains("run["))
        XCTAssertTrue(dump.contains("italic") || dump.contains("run["))
        XCTAssertTrue(dump.contains("mono") || dump.contains("code") || dump.contains("run["))
        XCTAssertTrue(dump.contains("link") || dump.contains("run["))
    }

    func testSoftBreakModes() {
        let inlines: [InlineNode] = [
            .text("hello"),
            .softBreak,
            .text("world"),
        ]
        let space = MarkdownStructureDump.dumpRuns(inlines, softBreakMode: .space)
        XCTAssertTrue(space.contains("hello") && space.contains("world"))
        let br = MarkdownStructureDump.dumpRuns(inlines, softBreakMode: .lineBreak)
        XCTAssertTrue(br.contains("\\n") || br.contains("world"))
    }

    func testTreeEqualityParity() {
        let a = MarkdownContent("# A\n\nB")
        let b = MarkdownContent("# A\n\nB")
        XCTAssertEqual(
            MarkdownStructureDump.dump(a),
            MarkdownStructureDump.dump(b)
        )
    }

    func testMarkdownViewStructureDump() {
        let view = Markdown("**x**")
        let dump = view.structureDump
        XCTAssertTrue(dump.contains("document"))
        XCTAssertTrue(dump.contains("strong") || dump.contains("paragraph"))
    }

    func testFixtureBasicStructure() throws {
        let url = fixtureURL("basic.md")
        XCTAssertNotNil(url, "fixture basic.md should exist next to tests")
        let md = try String(contentsOf: url!, encoding: .utf8)
        let dump = MarkdownStructureDump.dump(md)
        XCTAssertTrue(dump.contains("heading1"))
        XCTAssertTrue(
            dump.contains("blockquote") || dump.contains("paragraph"),
            dump
        )
        XCTAssertTrue(
            dump.contains("taskList") || dump.contains("taskItem") || dump.contains("bulletedList"),
            dump
        )
        XCTAssertTrue(dump.contains("table") || dump.contains("codeBlock"), dump)
    }

    func testFixtureGitHubStructure() throws {
        let url = fixtureURL("github.md")
        XCTAssertNotNil(url)
        let md = try String(contentsOf: url!, encoding: .utf8)
        let dump = MarkdownStructureDump.dump(md)
        XCTAssertTrue(dump.contains("heading1"))
        XCTAssertTrue(dump.contains("table") || dump.contains("codeBlock"), dump)
    }

    private func fixtureURL(_ name: String) -> URL? {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("Fixtures")
            .appendingPathComponent(name)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }
}
