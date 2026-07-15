//
//  ThemeValuesTests.swift
//  MarkdownCoreTests
//

import Foundation
import XCTest

@testable import MarkdownCore

final class ThemeValuesTests: XCTestCase {
    func testBasicThemeExists() {
        let theme = MarkdownTheme.basic
        XCTAssertEqual(theme.h1.fontProperties.scale, 2.0, accuracy: 0.001)
        XCTAssertEqual(theme.code.fontProperties.familyVariant, .monospaced)
        XCTAssertNotNil(theme.link.foregroundColor)
    }

    func testGitHubThemeOverrides() {
        let theme = MarkdownTheme.gitHub
        // MarkdownUI Theme+GitHub light link color
        XCTAssertEqual(theme.link.foregroundColor, RGBAColor(hex: 0x2C65CF))
        XCTAssertNotNil(theme.codeBlock.backgroundColor)
        XCTAssertEqual(theme.documentBackground, .white)
        XCTAssertEqual(theme.text.fontProperties.size, 16, accuracy: 0.001)
    }

    func testDocCThemeOverrides() {
        let theme = MarkdownTheme.docC
        XCTAssertEqual(theme.link.foregroundColor, RGBAColor(hex: 0x0066CC))
    }

    func testFluentBuilder() {
        let theme = MarkdownTheme.basic
            .link { attrs in
                var copy = attrs
                copy.foregroundColor = .purple
                return copy
            }
            .code { attrs in
                attrs.withFont { $0.scaled(by: 0.9) }
            }

        XCTAssertEqual(theme.link.foregroundColor, .purple)
        XCTAssertEqual(
            theme.code.fontProperties.scale,
            MarkdownTheme.basic.code.fontProperties.scale * 0.9,
            accuracy: 0.001
        )
    }

    func testHeadingAttributes() {
        let theme = MarkdownTheme.basic
        XCTAssertEqual(theme.headingAttributes(level: 1).fontProperties.scale, 2.0, accuracy: 0.001)
        XCTAssertEqual(theme.headingAttributes(level: 2).fontProperties.scale, 1.5, accuracy: 0.001)
        XCTAssertEqual(theme.headingAttributes(level: 99).fontProperties.size, theme.text.fontProperties.size, accuracy: 0.001)
    }

    func testRelativeSizePoints() {
        let font = FontProperties(size: 16, scale: 2)
        XCTAssertEqual(RelativeSize.em(0.5).points(relativeTo: font), 16, accuracy: 0.001) // 0.5 * 32
        XCTAssertEqual(RelativeSize.rem(0.5).points(relativeTo: font), 8, accuracy: 0.001) // 0.5 * 16
    }

    func testFontPropertiesScaledSize() {
        let props = FontProperties(size: 17, scale: 2)
        XCTAssertEqual(props.scaledSize, 34, accuracy: 0.001)
    }

    func testTextAttributesMerging() {
        let base = TextAttributes(foregroundColor: .black)
        let overlay = TextAttributes(backgroundColor: .yellow, underline: .single)
        let merged = base.merging(overlay)
        XCTAssertEqual(merged.foregroundColor, .black)
        XCTAssertEqual(merged.backgroundColor, .yellow)
        XCTAssertNotNil(merged.underline)
    }

    func testFontPropertiesMergingAccumulatesStyles() {
        let base = FontProperties(weight: .regular, size: 16, scale: 1)
        let italic = FontProperties(style: .italic)
        let mono = FontProperties(familyVariant: .monospaced, scale: 0.94)
        let merged = base.merging(italic).merging(mono)
        XCTAssertEqual(merged.style, .italic)
        XCTAssertEqual(merged.familyVariant, .monospaced)
        XCTAssertEqual(merged.scale, 0.94, accuracy: 0.001)
        XCTAssertEqual(merged.size, 16, accuracy: 0.001)
    }

    func testRGBAColorHex() {
        let c = RGBAColor(hex: 0xFF8000)
        XCTAssertEqual(c.red, 1.0, accuracy: 0.01)
        XCTAssertEqual(c.green, 128.0 / 255.0, accuracy: 0.01)
        XCTAssertEqual(c.blue, 0.0, accuracy: 0.01)
        XCTAssertEqual(c.alpha, 1.0, accuracy: 0.01)
    }

    func testThemeIsSendableCodable() throws {
        let theme = MarkdownTheme.gitHub
        let data = try JSONEncoder().encode(theme)
        let decoded = try JSONDecoder().decode(MarkdownTheme.self, from: data)
        XCTAssertEqual(theme, decoded)
    }
}
