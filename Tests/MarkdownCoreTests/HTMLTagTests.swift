//
//  HTMLTagTests.swift
//  MarkdownCoreTests
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation
import XCTest

@testable import MarkdownCore

final class HTMLTagTests: XCTestCase {
    func testInvalidTag() {
        XCTAssertNil(HTMLTag(""))
        XCTAssertNil(HTMLTag("foo"))
        XCTAssertNil(HTMLTag("<"))
        XCTAssertNil(HTMLTag("<>"))
    }

    func testOpeningTag() {
        let tag = HTMLTag("<sub>")
        XCTAssertEqual("sub", tag?.name)
    }

    func testOpeningTagWithAttributes() {
        let tag = HTMLTag(
            "<img src=\"img_girl.jpg\" alt=\"Girl in a jacket\" width=\"500\" height=\"600\">"
        )
        XCTAssertEqual("img", tag?.name)
    }

    func testClosingTag() {
        let tag = HTMLTag("</sub>")
        XCTAssertEqual(tag?.name, "sub")
    }

    func testSelfClosingTag() {
        XCTAssertEqual("br", HTMLTag("<br />")?.name)
    }
}
