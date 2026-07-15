//
//  RewriteCollectTests.swift
//  MarkdownCoreTests
//

import Foundation
import XCTest

@testable import MarkdownCore

final class RewriteCollectTests: XCTestCase {
    func testInlineRewrite() {
        let inlines: [InlineNode] = [
            .text("Hello"),
            .strong(children: [.text("world")]),
        ]

        let rewritten = inlines.rewrite { inline in
            switch inline {
            case .text(let t):
                return [.text(t.uppercased())]
            default:
                return [inline]
            }
        }

        XCTAssertEqual(
            rewritten,
            [
                .text("HELLO"),
                .strong(children: [.text("WORLD")]),
            ]
        )
    }

    func testInlineCollect() {
        let inlines: [InlineNode] = [
            .text("a"),
            .emphasis(children: [.text("b"), .strong(children: [.text("c")])]),
        ]

        let texts = inlines.collect { inline -> [String] in
            if case .text(let t) = inline { return [t] }
            return []
        }

        XCTAssertEqual(texts, ["a", "b", "c"])
    }

    func testBlockRewriteInlines() {
        let blocks: [BlockNode] = [
            .paragraph(content: [.text("hi"), .strong(children: [.text("there")])]),
            .heading(level: 1, content: [.text("Title")]),
        ]

        let rewritten = blocks.rewrite { (inline: InlineNode) -> [InlineNode] in
            if case .text(let t) = inline {
                return [.text(t + "!")]
            }
            return [inline]
        }

        XCTAssertEqual(
            rewritten,
            [
                .paragraph(content: [.text("hi!"), .strong(children: [.text("there!")])]),
                .heading(level: 1, content: [.text("Title!")]),
            ]
        )
    }

    func testBlockCollectInlines() {
        let blocks: [BlockNode] = [
            .blockquote(children: [
                .paragraph(content: [.link(destination: "https://a", children: [.text("A")])]),
            ]),
            .paragraph(content: [.image(source: "https://b", children: [.text("B")])]),
        ]

        let destinations = blocks.collectInlines { inline -> [String] in
            switch inline {
            case .link(let destination, _):
                return [destination]
            case .image(let source, _):
                return [source]
            default:
                return []
            }
        }

        XCTAssertEqual(destinations, ["https://a", "https://b"])
    }

    func testPlainTextFromInlines() {
        let inlines: [InlineNode] = [
            .text("Hello"),
            .softBreak,
            .strong(children: [.text("world")]),
            .lineBreak,
            .code("x"),
        ]
        XCTAssertEqual(inlines.renderPlainText(), "Hello world\nx")
    }
}
