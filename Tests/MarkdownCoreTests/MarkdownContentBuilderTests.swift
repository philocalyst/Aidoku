//
//  MarkdownContentBuilderTests.swift
//  MarkdownCoreTests
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation
import XCTest

@testable import MarkdownCore

final class MarkdownContentBuilderTests: XCTestCase {
    func testEmpty() {
        @MarkdownContentBuilder func build() -> MarkdownContent {}

        let result = build()

        XCTAssertEqual(.init(), result)
    }

    func testExpressions() {
        @MarkdownContentBuilder func build() -> MarkdownContent {
            "**First** paragraph."
            Paragraph {
                Strong("Second")
                " paragraph."
            }
        }

        let result = build()

        XCTAssertEqual(
            MarkdownContent(
                blocks: [
                    .paragraph(
                        content: [
                            .strong(children: [.text("First")]),
                            .text(" paragraph."),
                        ]
                    ),
                    .paragraph(
                        content: [
                            .strong(children: [.text("Second")]),
                            .text(" paragraph."),
                        ]
                    ),
                ]
            ),
            result
        )
    }

    func testForLoops() {
        @MarkdownContentBuilder func build() -> MarkdownContent {
            for i in 0...3 {
                "\(i)"
            }
        }

        let result = build()

        XCTAssertEqual(
            MarkdownContent(
                blocks: [
                    .paragraph(content: [.text("0")]),
                    .paragraph(content: [.text("1")]),
                    .paragraph(content: [.text("2")]),
                    .paragraph(content: [.text("3")]),
                ]
            ),
            result
        )
    }

    func testIf() {
        @MarkdownContentBuilder func build() -> MarkdownContent {
            "Something is:"
            if true {
                "true"
            }
        }

        let result = build()

        XCTAssertEqual(
            MarkdownContent(
                blocks: [
                    .paragraph(content: [.text("Something is:")]),
                    .paragraph(content: [.text("true")]),
                ]
            ),
            result
        )
    }

    func testIfElse() {
        @MarkdownContentBuilder func build(_ value: Bool) -> MarkdownContent {
            "Something is:"
            if value {
                "true"
            } else {
                "false"
            }
        }

        let result1 = build(true)
        let result2 = build(false)

        XCTAssertEqual(
            MarkdownContent(
                blocks: [
                    .paragraph(content: [.text("Something is:")]),
                    .paragraph(content: [.text("true")]),
                ]
            ),
            result1
        )
        XCTAssertEqual(
            MarkdownContent(
                blocks: [
                    .paragraph(content: [.text("Something is:")]),
                    .paragraph(content: [.text("false")]),
                ]
            ),
            result2
        )
    }
}
