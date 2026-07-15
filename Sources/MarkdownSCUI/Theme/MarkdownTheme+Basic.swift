//
//  MarkdownTheme+Basic.swift
//  MarkdownSCUI
//
//  SCUI chrome helpers for the built-in basic theme. Pure values live in
//  MarkdownCore.MarkdownTheme.basic; ViewBuilder overrides (if any) go here.
//

import MarkdownCore
import SwiftCrossUI

extension MarkdownViewStyles {
    /// Default SCUI chrome for ``MarkdownTheme/basic`` (no custom ViewBuilders).
    public static var basic: MarkdownViewStyles { MarkdownViewStyles() }
}
