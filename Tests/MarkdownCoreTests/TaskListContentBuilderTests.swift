//
//  TaskListContentBuilderTests.swift
//  MarkdownCoreTests
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation
import XCTest

@testable import MarkdownCore

final class TaskListContentBuilderTests: XCTestCase {
    func testEmpty() {
        @TaskListContentBuilder func build() -> [TaskListItem] {}

        let result = build()

        XCTAssertEqual([], result)
    }

    func testExpressions() {
        @TaskListContentBuilder func build() -> [TaskListItem] {
            "Flour"
            TaskListItem(isCompleted: true) {
                "Cheese"
            }
            TaskListItem {
                Paragraph {
                    "Tomatoes"
                }
            }
        }

        let result = build()

        XCTAssertEqual(
            [
                .init(isCompleted: false, children: [.paragraph(content: [.text("Flour")])]),
                .init(isCompleted: true, children: [.paragraph(content: [.text("Cheese")])]),
                .init(isCompleted: false, children: [.paragraph(content: [.text("Tomatoes")])]),
            ],
            result
        )
    }

    func testForLoops() {
        @TaskListContentBuilder func build() -> [TaskListItem] {
            for i in 0...3 {
                "\(i)"
            }
        }

        let result = build()

        XCTAssertEqual(
            [
                .init(isCompleted: false, children: [.paragraph(content: [.text("0")])]),
                .init(isCompleted: false, children: [.paragraph(content: [.text("1")])]),
                .init(isCompleted: false, children: [.paragraph(content: [.text("2")])]),
                .init(isCompleted: false, children: [.paragraph(content: [.text("3")])]),
            ],
            result
        )
    }

    func testIf() {
        @TaskListContentBuilder func build() -> [TaskListItem] {
            "Something is:"
            if true {
                TaskListItem(isCompleted: true) {
                    "true"
                }
            }
        }

        let result = build()

        XCTAssertEqual(
            [
                .init(isCompleted: false, children: [.paragraph(content: [.text("Something is:")])]),
                .init(isCompleted: true, children: [.paragraph(content: [.text("true")])]),
            ],
            result
        )
    }

    func testIfElse() {
        @TaskListContentBuilder func build(_ value: Bool) -> [TaskListItem] {
            "Something is:"
            if value {
                TaskListItem(isCompleted: true) {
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
                .init(isCompleted: false, children: [.paragraph(content: [.text("Something is:")])]),
                .init(isCompleted: true, children: [.paragraph(content: [.text("true")])]),
            ],
            result1
        )
        XCTAssertEqual(
            [
                .init(isCompleted: false, children: [.paragraph(content: [.text("Something is:")])]),
                .init(isCompleted: false, children: [.paragraph(content: [.text("false")])]),
            ],
            result2
        )
    }
}
