//
//  InlineNode.swift
//  MarkdownCore
//
//  Ported from gonzalezreal/swift-markdown-ui 2.4.1
//

import Foundation

/// An inline node in a GitHub-flavored Markdown document.
public enum InlineNode: Hashable, Sendable {
    case text(String)
    case softBreak
    case lineBreak
    case code(String)
    case html(String)
    case emphasis(children: [InlineNode])
    case strong(children: [InlineNode])
    case strikethrough(children: [InlineNode])
    case link(destination: String, children: [InlineNode])
    case image(source: String, children: [InlineNode])
}

extension InlineNode {
    /// Nested inline children for container inlines.
    public var children: [InlineNode] {
        get {
            switch self {
            case .emphasis(let children):
                return children
            case .strong(let children):
                return children
            case .strikethrough(let children):
                return children
            case .link(_, let children):
                return children
            case .image(_, let children):
                return children
            default:
                return []
            }
        }
        set {
            switch self {
            case .emphasis:
                self = .emphasis(children: newValue)
            case .strong:
                self = .strong(children: newValue)
            case .strikethrough:
                self = .strikethrough(children: newValue)
            case .link(let destination, _):
                self = .link(destination: destination, children: newValue)
            case .image(let source, _):
                self = .image(source: source, children: newValue)
            default:
                break
            }
        }
    }

    /// Stable kind tag for structure dumps / style keys.
    public var kindName: String {
        switch self {
        case .text: return "text"
        case .softBreak: return "softBreak"
        case .lineBreak: return "lineBreak"
        case .code: return "code"
        case .html: return "html"
        case .emphasis: return "emphasis"
        case .strong: return "strong"
        case .strikethrough: return "strikethrough"
        case .link: return "link"
        case .image: return "image"
        }
    }
}
