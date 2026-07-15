//
//  MarkdownEnvironment.swift
//  MarkdownSCUI
//

import Foundation
import MarkdownCore
import SwiftCrossUI

// MARK: - Environment keys

private struct SoftBreakModeKey: EnvironmentKey {
    static let defaultValue: SoftBreak.Mode = .space
}

private struct MarkdownThemeKey: EnvironmentKey {
    static let defaultValue: MarkdownTheme = .basic
}

private struct MarkdownViewStylesKey: EnvironmentKey {
    static let defaultValue: MarkdownViewStyles = MarkdownViewStyles()
}

private struct MarkdownBaseURLKey: EnvironmentKey {
    static let defaultValue: URL? = nil
}

private struct MarkdownImageBaseURLKey: EnvironmentKey {
    static let defaultValue: URL? = nil
}

private struct MarkdownListLevelKey: EnvironmentKey {
    static let defaultValue: Int = 0
}

private struct MarkdownOpenURLKey: EnvironmentKey {
    static let defaultValue: MarkdownOpenURLAction? = nil
}

private struct MarkdownImageProviderKey: EnvironmentKey {
    static let defaultValue: AnyMarkdownImageProvider = AnyMarkdownImageProvider(DefaultImageProvider())
}

private struct MarkdownInlineImageProviderKey: EnvironmentKey {
    static let defaultValue: AnyMarkdownInlineImageProvider = AnyMarkdownInlineImageProvider(
        DefaultInlineImageProvider()
    )
}

private struct MarkdownCodeSyntaxHighlighterKey: EnvironmentKey {
    static let defaultValue: AnyCodeSyntaxHighlighter = AnyCodeSyntaxHighlighter(.plainText)
}

private struct MarkdownTextStyleOverrideKey: EnvironmentKey {
    static let defaultValue: TextAttributes? = nil
}

extension EnvironmentValues {
    /// Active Markdown theme (pure values from MarkdownCore).
    public var markdownTheme: MarkdownTheme {
        get { self[MarkdownThemeKey.self] }
        set { self[MarkdownThemeKey.self] = newValue }
    }

    /// Optional SCUI ViewBuilder block-style overrides.
    public var markdownViewStyles: MarkdownViewStyles {
        get { self[MarkdownViewStylesKey.self] }
        set { self[MarkdownViewStylesKey.self] = newValue }
    }

    /// Soft-break rendering mode.
    public var markdownSoftBreakMode: SoftBreak.Mode {
        get { self[SoftBreakModeKey.self] }
        set { self[SoftBreakModeKey.self] = newValue }
    }

    /// Base URL for resolving relative Markdown links.
    public var markdownBaseURL: URL? {
        get { self[MarkdownBaseURLKey.self] }
        set { self[MarkdownBaseURLKey.self] = newValue }
    }

    /// Base URL for resolving relative Markdown image sources.
    public var markdownImageBaseURL: URL? {
        get { self[MarkdownImageBaseURLKey.self] }
        set { self[MarkdownImageBaseURLKey.self] = newValue }
    }

    /// Nested list depth (0 = top level).
    public var markdownListLevel: Int {
        get { self[MarkdownListLevelKey.self] }
        set { self[MarkdownListLevelKey.self] = newValue }
    }

    /// Optional override for link opening (falls back to `openURL`).
    public var markdownOpenURL: MarkdownOpenURLAction? {
        get { self[MarkdownOpenURLKey.self] }
        set { self[MarkdownOpenURLKey.self] = newValue }
    }

    /// Block image provider.
    public var markdownImageProvider: AnyMarkdownImageProvider {
        get { self[MarkdownImageProviderKey.self] }
        set { self[MarkdownImageProviderKey.self] = newValue }
    }

    /// Inline image provider.
    public var markdownInlineImageProvider: AnyMarkdownInlineImageProvider {
        get { self[MarkdownInlineImageProviderKey.self] }
        set { self[MarkdownInlineImageProviderKey.self] = newValue }
    }

    /// Code syntax highlighter.
    public var markdownCodeSyntaxHighlighter: AnyCodeSyntaxHighlighter {
        get { self[MarkdownCodeSyntaxHighlighterKey.self] }
        set { self[MarkdownCodeSyntaxHighlighterKey.self] = newValue }
    }

    /// Ambient text-style override applied inside block styles.
    public var markdownTextStyleOverride: TextAttributes? {
        get { self[MarkdownTextStyleOverrideKey.self] }
        set { self[MarkdownTextStyleOverrideKey.self] = newValue }
    }
}

// MARK: - Open URL

/// Action used when the user activates a Markdown link.
public struct MarkdownOpenURLAction: @unchecked Sendable {
    private let handler: @MainActor (URL) -> Void

    public init(_ handler: @escaping @MainActor (URL) -> Void) {
        self.handler = handler
    }

    @MainActor
    public func callAsFunction(_ url: URL) {
        handler(url)
    }
}

// MARK: - Theme / style transform helpers

private struct MarkdownThemeTransform<Content: View>: View {
    @Environment(\.markdownTheme) private var theme
    let content: Content
    let transform: (MarkdownTheme) -> MarkdownTheme

    var body: some View {
        content.environment(\.markdownTheme, transform(theme))
    }
}

private struct MarkdownViewStylesTransform<Content: View>: View {
    @Environment(\.markdownViewStyles) private var styles
    let content: Content
    let transform: (MarkdownViewStyles) -> MarkdownViewStyles

    var body: some View {
        content.environment(\.markdownViewStyles, transform(styles))
    }
}

// MARK: - View modifiers

extension View {
    /// Sets the Markdown theme for this view hierarchy.
    public func markdownTheme(_ theme: MarkdownTheme) -> some View {
        environment(\.markdownTheme, theme)
    }

    /// Sets SCUI ViewBuilder block-style overrides for this view hierarchy.
    public func markdownViewStyles(_ styles: MarkdownViewStyles) -> some View {
        environment(\.markdownViewStyles, styles)
    }

    /// Overrides a specific text style of the current theme.
    public func markdownTextStyle(
        _ keyPath: WritableKeyPath<MarkdownTheme, TextAttributes>,
        _ attributes: TextAttributes
    ) -> some View {
        MarkdownThemeTransform(content: self) { theme in
            var t = theme
            t[keyPath: keyPath] = attributes
            return t
        }
    }

    /// Applies an ambient text-style override to nested Markdown content.
    public func markdownTextStyle(_ attributes: TextAttributes) -> some View {
        environment(\.markdownTextStyleOverride, attributes)
    }

    /// Overrides a block style of the current theme using a protocol-style closure.
    public func markdownBlockStyle<Body: View>(
        _ keyPath: WritableKeyPath<MarkdownViewStyles, AnyMarkdownBlockStyle<BlockConfiguration>?>,
        @ViewBuilder body: @escaping @MainActor (BlockConfiguration) -> Body
    ) -> some View {
        MarkdownViewStylesTransform(content: self) { styles in
            var s = styles
            s[keyPath: keyPath] = AnyMarkdownBlockStyle(body: body)
            return s
        }
    }

    /// Overrides the code-block style of the current theme.
    public func markdownBlockStyle<Body: View>(
        _ keyPath: WritableKeyPath<MarkdownViewStyles, AnyMarkdownBlockStyle<CodeBlockConfiguration>?>,
        @ViewBuilder body: @escaping @MainActor (CodeBlockConfiguration) -> Body
    ) -> some View {
        MarkdownViewStylesTransform(content: self) { styles in
            var s = styles
            s[keyPath: keyPath] = AnyMarkdownBlockStyle(body: body)
            return s
        }
    }

    /// Overrides the table-cell style of the current theme.
    public func markdownBlockStyle<Body: View>(
        _ keyPath: WritableKeyPath<MarkdownViewStyles, AnyMarkdownBlockStyle<TableCellConfiguration>?>,
        @ViewBuilder body: @escaping @MainActor (TableCellConfiguration) -> Body
    ) -> some View {
        MarkdownViewStylesTransform(content: self) { styles in
            var s = styles
            s[keyPath: keyPath] = AnyMarkdownBlockStyle(body: body)
            return s
        }
    }

    /// Overrides a list-marker style of the current theme.
    public func markdownBlockStyle<Body: View>(
        _ keyPath: WritableKeyPath<MarkdownViewStyles, AnyMarkdownBlockStyle<ListMarkerConfiguration>?>,
        @ViewBuilder body: @escaping @MainActor (ListMarkerConfiguration) -> Body
    ) -> some View {
        MarkdownViewStylesTransform(content: self) { styles in
            var s = styles
            s[keyPath: keyPath] = AnyMarkdownBlockStyle(body: body)
            return s
        }
    }

    /// Overrides the task-list marker style of the current theme.
    public func markdownBlockStyle<Body: View>(
        _ keyPath: WritableKeyPath<MarkdownViewStyles, AnyMarkdownBlockStyle<TaskListMarkerConfiguration>?>,
        @ViewBuilder body: @escaping @MainActor (TaskListMarkerConfiguration) -> Body
    ) -> some View {
        MarkdownViewStylesTransform(content: self) { styles in
            var s = styles
            s[keyPath: keyPath] = AnyMarkdownBlockStyle(body: body)
            return s
        }
    }

    /// Overrides the thematic-break style of the current theme.
    public func markdownBlockStyle<Body: View>(
        _ keyPath: WritableKeyPath<MarkdownViewStyles, AnyMarkdownBlockStyle<Void>?>,
        @ViewBuilder body: @escaping @MainActor () -> Body
    ) -> some View {
        MarkdownViewStylesTransform(content: self) { styles in
            var s = styles
            s[keyPath: keyPath] = AnyMarkdownBlockStyle(body: body)
            return s
        }
    }

    /// Sets the block image provider.
    public func markdownImageProvider<P: MarkdownImageProvider>(_ provider: P) -> some View {
        environment(\.markdownImageProvider, AnyMarkdownImageProvider(provider))
    }

    /// Sets the inline image provider.
    public func markdownInlineImageProvider<P: MarkdownInlineImageProvider>(_ provider: P)
        -> some View
    {
        environment(\.markdownInlineImageProvider, AnyMarkdownInlineImageProvider(provider))
    }

    /// Sets the code syntax highlighter.
    public func markdownCodeSyntaxHighlighter<H: CodeSyntaxHighlighter>(_ highlighter: H)
        -> some View
    {
        environment(\.markdownCodeSyntaxHighlighter, AnyCodeSyntaxHighlighter(highlighter))
    }

    /// Soft-break rendering mode for inline text.
    public func markdownSoftBreakMode(_ mode: SoftBreak.Mode) -> some View {
        environment(\.markdownSoftBreakMode, mode)
    }

    /// Custom handler for Markdown link activation (SCUI `openURL` equivalent pattern).
    public func onOpenURL(_ action: @escaping @MainActor (URL) -> Void) -> some View {
        environment(\.markdownOpenURL, MarkdownOpenURLAction(action))
    }
}
