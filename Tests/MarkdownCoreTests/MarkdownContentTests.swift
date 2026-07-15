//
//  MarkdownContentTests.swift
//  MarkdownCoreTests
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation
import XCTest

@testable import MarkdownCore

final class MarkdownContentTests: XCTestCase {
    func testEmpty() {
        let content = MarkdownContent("")

        XCTAssertEqual(MarkdownContent {}, content)
        XCTAssertEqual("", content.renderMarkdown())
    }

    func testBlockquote() {
        let markdown = """
            > Hello
            >\u{20}
            > > World
            """

        let content = MarkdownContent(markdown)

        XCTAssertEqual(
            MarkdownContent {
                Blockquote {
                    "Hello"
                    Blockquote {
                        "World"
                    }
                }
            },
            content
        )
        XCTAssertEqual(markdown, content.renderMarkdown())
    }

    func testList() {
        let markdown = """
            1.  one
            2.  two
                  - nested 1
                  - nested 2
            """

        let content = MarkdownContent(markdown)

        XCTAssertEqual(
            MarkdownContent {
                NumberedList {
                    "one"
                    ListItem {
                        "two"
                        BulletedList {
                            "nested 1"
                            "nested 2"
                        }
                    }
                }
            },
            content
        )
        XCTAssertEqual(markdown, content.renderMarkdown())
    }

    func testLooseList() {
        let markdown = """
            9.  one

            10. two
            \u{20}\u{20}\u{20}\u{20}
                  - nested 1
                  - nested 2
            """

        let content = MarkdownContent(markdown)

        XCTAssertEqual(
            MarkdownContent {
                NumberedList(tight: false, start: 9) {
                    "one"
                    ListItem {
                        "two"
                        BulletedList {
                            "nested 1"
                            "nested 2"
                        }
                    }
                }
            },
            content
        )
        XCTAssertEqual(markdown, content.renderMarkdown())
    }

    func testTaskList() {
        let markdown = """
            - [ ] one
            - [x] two
            """

        let content = MarkdownContent(markdown)

        XCTAssertEqual(
            MarkdownContent {
                TaskList {
                    "one"
                    TaskListItem(isCompleted: true) {
                        "two"
                    }
                }
            },
            content
        )
        XCTAssertEqual(markdown, content.renderMarkdown())
    }

    func testCodeBlock() {
        let markdown = """
            ``` swift
            let a = 5
            let b = 42
            ```
            """

        let content = MarkdownContent(markdown)

        XCTAssertEqual(
            MarkdownContent {
                CodeBlock(language: "swift") {
                    """
                    let a = 5
                    let b = 42

                    """
                }
            },
            content
        )
        XCTAssertEqual(markdown, content.renderMarkdown())
    }

    func testParagraph() {
        let markdown = "Hello world\\!"

        let content = MarkdownContent(markdown)

        XCTAssertEqual(
            MarkdownContent {
                Paragraph {
                    "Hello world!"
                }
            },
            content
        )
        XCTAssertEqual(markdown, content.renderMarkdown())
    }

    func testHeading() {
        let markdown = """
            # Hello

            ## World
            """

        let content = MarkdownContent(markdown)

        XCTAssertEqual(
            MarkdownContent {
                Heading {
                    "Hello"
                }
                Heading(.level2) {
                    "World"
                }
            },
            content
        )
        XCTAssertEqual(markdown, content.renderMarkdown())
    }

    func testTable() {
        let markdown = """
            |Default|Leading|Center|Trailing|
            | --- | :-- | :-: | --: |
            |git status|git status|git status|git status|
            |git diff|git diff|git diff|git diff|
            """

        let content = MarkdownContent(markdown)

        XCTAssertEqual(
            MarkdownContent {
                TextTable {
                    TextTableColumn<[String]>(title: "Default", value: \.[0])
                    TextTableColumn(alignment: .leading, title: "Leading", value: \.[1])
                    TextTableColumn(alignment: .center, title: "Center", value: \.[2])
                    TextTableColumn(alignment: .trailing, title: "Trailing", value: \.[3])
                } rows: {
                    TextTableRow(Array(repeating: "git status", count: 4))
                    TextTableRow(Array(repeating: "git diff", count: 4))
                }
            },
            content
        )
        XCTAssertEqual(markdown, content.renderMarkdown())
    }

    func testThematicBreak() {
        let markdown = """
            Foo

            -----

            Bar
            """

        let content = MarkdownContent(markdown)

        XCTAssertEqual(
            MarkdownContent {
                "Foo"
                ThematicBreak()
                "Bar"
            },
            content
        )
        XCTAssertEqual(markdown, content.renderMarkdown())
    }

    func testSoftBreak() {
        let markdown = "Hello\nWorld"

        let content = MarkdownContent(markdown)

        XCTAssertEqual(
            MarkdownContent {
                Paragraph {
                    "Hello"
                    SoftBreak()
                    "World"
                }
            },
            content
        )
        XCTAssertEqual(markdown, content.renderMarkdown())
    }

    func testLineBreak() {
        let markdown = "Hello  \nWorld"

        let content = MarkdownContent(markdown)

        XCTAssertEqual(
            MarkdownContent {
                Paragraph {
                    "Hello"
                    LineBreak()
                    "World"
                }
            },
            content
        )
        XCTAssertEqual(markdown, content.renderMarkdown())
    }

    func testCode() {
        let markdown = "Returns `nil`."

        let content = MarkdownContent(markdown)

        XCTAssertEqual(
            MarkdownContent {
                Paragraph {
                    "Returns "
                    Code("nil")
                    "."
                }
            },
            content
        )
        XCTAssertEqual(markdown, content.renderMarkdown())
    }

    func testEmphasis() {
        let markdown = "Hello *world*."

        let content = MarkdownContent(markdown)

        XCTAssertEqual(
            MarkdownContent {
                Paragraph {
                    "Hello "
                    Emphasis("world")
                    "."
                }
            },
            content
        )
        XCTAssertEqual(markdown, content.renderMarkdown())
    }

    func testStrong() {
        let markdown = "Hello **world**."

        let content = MarkdownContent(markdown)

        XCTAssertEqual(
            MarkdownContent {
                Paragraph {
                    "Hello "
                    Strong("world")
                    "."
                }
            },
            content
        )
        XCTAssertEqual(markdown, content.renderMarkdown())
    }

    func testStrikethrough() {
        let markdown = "Hello ~~world~~."

        let content = MarkdownContent(markdown)

        XCTAssertEqual(
            MarkdownContent {
                Paragraph {
                    "Hello "
                    Strikethrough("world")
                    "."
                }
            },
            content
        )
        XCTAssertEqual(markdown, content.renderMarkdown())
    }

    func testLink() {
        let markdown = "Hello [world](https://example.com)."

        let content = MarkdownContent(markdown)

        XCTAssertEqual(
            MarkdownContent {
                Paragraph {
                    "Hello "
                    InlineLink("world", destination: URL(string: "https://example.com")!)
                    "."
                }
            },
            content
        )
        XCTAssertEqual(markdown, content.renderMarkdown())
    }

    func testImage() {
        let markdown = "![Puppy](https://picsum.photos/id/237/200/300)"

        let content = MarkdownContent(markdown)

        XCTAssertEqual(
            MarkdownContent {
                Paragraph {
                    InlineImage("Puppy", source: URL(string: "https://picsum.photos/id/237/200/300")!)
                }
            },
            content
        )
        XCTAssertEqual(markdown, content.renderMarkdown())
    }

    func testRenderPlainText() {
        let content = MarkdownContent {
            Paragraph {
                "Hello "
                Strong("world")
                "."
            }
        }
        let plain = content.renderPlainText()
        XCTAssertTrue(plain.contains("Hello"))
        XCTAssertTrue(plain.contains("world"))
    }

    func testRenderHTML() {
        let content = MarkdownContent("Hello **world**.")
        let html = content.renderHTML()
        XCTAssertTrue(html.contains("<strong>") || html.contains("<p>"))
        XCTAssertTrue(html.contains("world"))
    }

    func testChildContent() {
        let content = MarkdownContent {
            Blockquote {
                "Quoted"
            }
        }
        XCTAssertNotNil(content.childContent)
        XCTAssertEqual(
            content.childContent,
            MarkdownContent {
                "Quoted"
            }
        )
    }
}
