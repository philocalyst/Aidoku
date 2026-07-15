//
//  InlineContentBuilderTests.swift
//  MarkdownCoreTests
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation
import XCTest

@testable import MarkdownCore

final class InlineContentBuilderTests: XCTestCase {
    func testEmpty() {
        @InlineContentBuilder func build() -> InlineContent {}

        let result = build()

        XCTAssertEqual(.init(), result)
    }

    func testExpressions() {
        @InlineContentBuilder func build() -> InlineContent {
            "Hello"
            SoftBreak()
            "world!"
            LineBreak()
            Code("let a = b")
            Strikethrough {
                "This is a "
                Strong("mistake, ")
                Emphasis("right?")
            }
            InlineLink("Hurricane", destination: URL(string: "https://w.wiki/qYn")!)
            InlineImage("Puppy", source: URL(string: "https://picsum.photos/id/237/200/300")!)
        }

        let result = build()

        XCTAssertEqual(
            InlineContent(
                inlines: [
                    .text("Hello"),
                    .softBreak,
                    .text("world!"),
                    .lineBreak,
                    .code("let a = b"),
                    .strikethrough(
                        children: [
                            .text("This is a "),
                            .strong(children: [.text("mistake, ")]),
                            .emphasis(children: [.text("right?")]),
                        ]
                    ),
                    .link(destination: "https://w.wiki/qYn", children: [.text("Hurricane")]),
                    .image(source: "https://picsum.photos/id/237/200/300", children: [.text("Puppy")]),
                ]
            ),
            result
        )
    }

    func testForLoops() {
        @InlineContentBuilder func build() -> InlineContent {
            for i in 0...3 {
                "\(i)"
            }
        }

        let result = build()

        XCTAssertEqual(
            InlineContent(
                inlines: [
                    .text("0"),
                    .text("1"),
                    .text("2"),
                    .text("3"),
                ]
            ),
            result
        )
    }

    func testIf() {
        @InlineContentBuilder func build() -> InlineContent {
            "Something is "
            if true {
                Emphasis {
                    "true"
                }
            }
        }

        let result = build()

        XCTAssertEqual(
            InlineContent(
                inlines: [
                    .text("Something is "),
                    .emphasis(children: [.text("true")]),
                ]
            ),
            result
        )
    }

    func testIfElse() {
        @InlineContentBuilder func build(_ value: Bool) -> InlineContent {
            "Something is "
            if value {
                Emphasis {
                    "true"
                }
            } else {
                "false"
            }
        }

        let result1 = build(true)
        let result2 = build(false)

        XCTAssertEqual(
            InlineContent(
                inlines: [
                    .text("Something is "),
                    .emphasis(children: [.text("true")]),
                ]
            ),
            result1
        )
        XCTAssertEqual(
            InlineContent(
                inlines: [
                    .text("Something is "),
                    .text("false"),
                ]
            ),
            result2
        )
    }
}
