//
//  ListContentBuilderTests.swift
//  MarkdownCoreTests
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation
import XCTest

@testable import MarkdownCore

final class ListContentBuilderTests: XCTestCase {
    func testEmpty() {
        @ListContentBuilder func build() -> [ListItem] {}

        let result = build()

        XCTAssertEqual([], result)
    }

    func testExpressions() {
        @ListContentBuilder func build() -> [ListItem] {
            "Flour"
            ListItem {
                "Cheese"
            }
            ListItem {
                Paragraph {
                    "Tomatoes"
                }
            }
        }

        let result = build()

        XCTAssertEqual(
            [
                .init(children: [.paragraph(content: [.text("Flour")])]),
                .init(children: [.paragraph(content: [.text("Cheese")])]),
                .init(children: [.paragraph(content: [.text("Tomatoes")])]),
            ],
            result
        )
    }

    func testForLoops() {
        @ListContentBuilder func build() -> [ListItem] {
            for i in 0...3 {
                "\(i)"
            }
        }

        let result = build()

        XCTAssertEqual(
            [
                .init(children: [.paragraph(content: [.text("0")])]),
                .init(children: [.paragraph(content: [.text("1")])]),
                .init(children: [.paragraph(content: [.text("2")])]),
                .init(children: [.paragraph(content: [.text("3")])]),
            ],
            result
        )
    }

    func testIf() {
        @ListContentBuilder func build() -> [ListItem] {
            "Something is:"
            if true {
                ListItem {
                    "true"
                }
            }
        }

        let result = build()

        XCTAssertEqual(
            [
                .init(children: [.paragraph(content: [.text("Something is:")])]),
                .init(children: [.paragraph(content: [.text("true")])]),
            ],
            result
        )
    }

    func testIfElse() {
        @ListContentBuilder func build(_ value: Bool) -> [ListItem] {
            "Something is:"
            if value {
                ListItem {
                    "true"
                }
            } else {
                "false"
            }
        }

        let result1 = build(true)
        let result2 = build(false)

        XCTAssertEqual(
            [
                .init(children: [.paragraph(content: [.text("Something is:")])]),
                .init(children: [.paragraph(content: [.text("true")])]),
            ],
            result1
        )
        XCTAssertEqual(
            [
                .init(children: [.paragraph(content: [.text("Something is:")])]),
                .init(children: [.paragraph(content: [.text("false")])]),
            ],
            result2
        )
    }
}
