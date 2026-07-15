//
//  TextRun.swift
//  MarkdownSCUI
//
//  Render-only styled run (not part of the MarkdownCore AST).
//

import Foundation
import MarkdownCore

/// A single styled run of text ready for SCUI rendering.
///
/// `attributes` are pure ``MarkdownCore/TextAttributes`` values; `linkURL` is
/// render-only state produced while walking link inlines. `imageSource` is set
/// for inline image placeholders so providers / custom renderers can load media.
public struct TextRun: Hashable, Sendable, Identifiable {
    public var id: Int
    public var text: String
    public var attributes: TextAttributes
    public var linkURL: URL?
    /// When non-nil, this run is an inline-image placeholder for `imageSource`.
    public var imageSource: String?

    public init(
        id: Int = 0,
        text: String,
        attributes: TextAttributes = TextAttributes(),
        linkURL: URL? = nil,
        imageSource: String? = nil
    ) {
        self.id = id
        self.text = text
        self.attributes = attributes
        self.linkURL = linkURL
        self.imageSource = imageSource
    }
}

extension Array where Element == TextRun {
    /// Flatten to a single string (for structure dumps / plain rendering).
    public var plainText: String {
        map(\.text).joined()
    }
}
