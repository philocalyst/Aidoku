//
//  MarkdownTheme+GitHub.swift
//  MarkdownSCUI
//
//  SCUI chrome for the GitHub theme. Pure values: MarkdownCore.MarkdownTheme.gitHub.
//

import MarkdownCore
import SwiftCrossUI

extension MarkdownViewStyles {
    /// SCUI block chrome that complements ``MarkdownTheme/gitHub`` values.
    ///
    /// Headings 1–2 already draw a divider in the default ``HeadingBlockView``;
    /// this bag is a stable extension point for app-level GitHub polish.
    public static var gitHub: MarkdownViewStyles { MarkdownViewStyles() }

    /// SCUI block chrome for ``MarkdownTheme/docC``.
    public static var docC: MarkdownViewStyles { MarkdownViewStyles() }
}
