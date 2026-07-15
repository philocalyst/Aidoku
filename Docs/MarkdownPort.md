# Markdown Port Architecture

Status: **Production-ready for SCUI** — MarkdownCore owns parse/AST/DSL/theme values;
MarkdownSCUI only renders. AidokuAppUI `ExpandableMarkdownDescription` uses
`MarkdownSCUI.Markdown`.

## Goals

1. **Single source of truth** for parse + AST + pure style values: `MarkdownCore`
2. **SCUI only renders**: views, image providers, highlighters, environment modifiers
3. **MarkdownUI-shaped API** for app code (`Markdown`, themes, DSL builders, block styles)
4. **Platforms**: Apple + Linux + Windows SCUI text backends (no Android)

## Module split

```
Markdown string / DSL
        │
        ▼
┌───────────────────┐
│   MarkdownCore    │  cmark-gfm parse → BlockNode / InlineNode
│                   │  MarkdownContent + result builders
│                   │  Pure MarkdownTheme / TextAttributes / RGBAColor
│                   │  .basic / .gitHub / .docC value themes
└─────────┬─────────┘
          │ import (re-exported by SCUI)
          ▼
┌───────────────────┐
│   MarkdownSCUI    │  Markdown view tree (blocks + inlines)
│                   │  TextRun flatten + SCUI Font/Color map
│                   │  MarkdownViewStyles (ViewBuilder overrides)
│                   │  ImageProvider / CodeSyntaxHighlighter
│                   │  .onOpenURL / environment modifiers
└───────────────────┘
          │
          ▼
┌───────────────────┐
│  AidokuAppUI      │  ExpandableMarkdownDescription → Markdown
└───────────────────┘
```

| Concern | Module | Notes |
|--------|--------|--------|
| GFM parse (cmark-gfm) | **MarkdownCore** | `MarkdownContent(_:)`, `[BlockNode](markdown:)` |
| AST (`BlockNode`, `InlineNode`, tables, task lists) | **MarkdownCore** | Hashable/Sendable value types |
| Content DSL (`Heading`, `Paragraph`, `Strong`, …) | **MarkdownCore** | Result builders |
| Pure theme values | **MarkdownCore** | `.basic` / `.gitHub` / `.docC` |
| SCUI views | **MarkdownSCUI** | `Markdown`, block/inline views |
| Styled runs | **MarkdownSCUI** | `TextRun` (+ optional `linkURL` / `imageSource`) |
| ViewBuilder block chrome | **MarkdownSCUI** | `MarkdownViewStyles` + `.markdownBlockStyle` |
| Network / local images | **MarkdownSCUI** | `MarkdownImageProvider` / inline providers |
| Syntax highlight | **MarkdownSCUI** | `CodeSyntaxHighlighter` → `[TextRun]` |
| Link activation | **MarkdownSCUI** | `.onOpenURL` → `MarkdownOpenURLAction` / SCUI `openURL` |

## Dependency rule

```
MarkdownSCUI → MarkdownCore → cmark-gfm (+ extensions)
MarkdownCore ↛ SwiftCrossUI / UIKit / AppKit
AidokuAppUI  → MarkdownSCUI (not MarkdownCore directly required)
```

Never move SCUI or platform views into Core. If a pure type is needed by both
(e.g. `kindName`, `plainText`, theme values), add it to Core.

## Public entry points (app code)

```swift
import MarkdownSCUI   // @_exported import MarkdownCore

Markdown("# Hello **world**")
    .markdownTheme(.gitHub)
    .markdownImageProvider(.default)
    .markdownCodeSyntaxHighlighter(.basicKeywords)
    .onOpenURL { url in … }

Markdown {
    Heading(.level2) { "Title" }
    Paragraph {
        Strong("Bold")
        " and "
        InlineLink("link", destination: URL(string: "https://example.com")!)
    }
}
```

### Theme layers

1. **`MarkdownCore.MarkdownTheme`** — pure data (`TextAttributes`, `BlockStyleValues`,
   list/table markers, `documentBackground`). Fully `Sendable` + `Codable`.
2. **`MarkdownSCUI` bridges** — extensions map `RGBAColor` → SCUI `Color`,
   `FontProperties` → SCUI `Font`, margins → `EdgeInsets`.
3. **`MarkdownViewStyles`** — optional type-erased `ViewBuilder` overrides
   (paragraph, code block, table cell, list markers, …), stored in environment
   separately so Core stays UI-free. Static bags: `.basic` / `.gitHub` / `.docC`.

### Built-in themes (value parity with MarkdownUI 2.4.1)

| Theme | Source of values | Notes |
|-------|------------------|--------|
| `.basic` | MarkdownUI `Theme.basic` | Semibold headings (2 / 1.5 / 1.17 / 1 / 0.83 / 0.67 em); code 0.94em mono |
| `.gitHub` | MarkdownUI `Theme+GitHub` light palette | 16pt body, link `#2C65CF`, secondary bg `#F7F7F9`, alternating table rows |
| `.docC` | MarkdownUI `Theme+DocC` light palette | Link `#0066CC`, rounded code/aside chrome, larger heading scales |

Dark adaptive colors from MarkdownUI asset pairs are **not** mirrored (SCUI has no
asset catalog path); light palettes are intentional.

## Render pipeline

1. `MarkdownContent` holds `[BlockNode]` from Core (cmark-gfm with autolink,
   strikethrough, tagfilter, tasklist, table).
2. `BlockNodeView` dispatches to per-block SCUI views (all GFM block kinds).
3. Leaf text blocks call `InlineRunBuilder.runs(from:theme:softBreakMode:)` → `[TextRun]`.
4. `InlineTextView` / `TextRunsView` draw runs with resolved fonts/colors; links use
   `Button` + `markdownOpenURL` / SCUI `openURL`.
5. Sole-image paragraphs use `MarkdownImageProvider`; inline images become
   placeholder runs with `imageSource` set.
6. Fenced code → `CodeSyntaxHighlighter.highlightCode` → monospaced runs.
7. Tables honor `RawTableColumnAlignment` (leading / center / trailing) and draw
   cell borders from `TableStyleValues`.

## Block coverage

| Block | View | Notes |
|-------|------|--------|
| Paragraph | `ParagraphBlockView` | Sole-image → image provider |
| Heading 1–6 | `HeadingBlockView` | H1/H2 default divider under title |
| Blockquote | `BlockquoteBlockView` | Leading bar when `leadingBarWidth > 0` |
| Code block | `CodeBlockView` | Horizontal scroll + highlighter |
| HTML block | `HTMLBlockView` | Monospaced passthrough |
| Bulleted list | `BulletedListView` | Nested disc/circle/square markers |
| Numbered list | `NumberedListView` | Nested decimal/alpha/roman |
| Task list | `TaskListView` | Checkbox markers + style hooks |
| Table | `TableBlockView` | Alignment + borders + alt rows |
| Thematic break | `ThematicBreakView` | Colored rule |

## Extensibility

### Image providers

```swift
public protocol MarkdownImageProvider: Sendable {
    associatedtype Body: View
    @MainActor @ViewBuilder func makeImage(url: URL?) -> Body
}

public protocol MarkdownInlineImageProvider: Sendable {
    func image(with url: URL, label: String) async throws -> ImageFormats.Image<RGBA>
}
```

Built-ins: `DefaultImageProvider` / `.default`, `LocalFileImageProvider` / `.localFile`,
plus matching inline providers. Loading uses `URLSession` + `ImageFormats` (Apple /
Linux / Windows).

### Code syntax highlighter

```swift
public protocol CodeSyntaxHighlighter: Sendable {
    func highlightCode(_ code: String, language: String?) -> [TextRun]
}
```

Built-ins: `.plainText`, `.basicKeywords` (Swift / JSON / generic).

### Link open

```swift
.markdown…  // view tree
.onOpenURL { url in
    // custom handling; else SCUI openURL environment is used
}
```

### Block styles

```swift
.markdownBlockStyle(\.paragraphStyle) { config in
    config.label.padding(8)
}
.markdownBlockStyle(\.codeBlockStyle) { config in
    config.label.background(.gray)
}
.markdownBlockStyle(\.tableCellStyle) { config in
    // config.alignment is RawTableColumnAlignment
    config.label
}
```

## App wiring

`Sources/AidokuAppUI/Manga/ExpandableMarkdownDescription.swift` renders with
`MarkdownSCUI.Markdown`:

- Collapsed: first N non-empty lines (classic Aidoku `ExpandableTextView` rule)
- Expanded: full markdown string
- Theme: compact secondary body (`descriptionTheme` based on `.basic`)

`MangaDetailView` already hosts `ExpandableMarkdownDescription(markdown:)`.

## What was removed (Compat era)

| Former Compat type | Now |
|--------------------|-----|
| Lightweight GFM parser | Core cmark-gfm (`MarkdownParser.swift`) |
| Duplicate `BlockNode` / `InlineNode` | Core AST |
| SCUI-shaped `TextAttributes` (`Font.Weight`, `Color`) | Core pure attributes + SCUI map |
| SCUI-owned `MarkdownTheme.basic/gitHub` | Core themes + SCUI chrome helpers |
| Compat `MarkdownContentBuilder` / inline DSL | Core DSL |
| Plain-text stripper in ExpandableMarkdown | Real `Markdown` view |

There is **no** `Sources/MarkdownSCUI/Compat/` tree; AST/parse/DSL must not be
redefined outside Core.

## Parity vs [swift-markdown-ui](https://github.com/gonzalezreal/swift-markdown-ui) 2.4.1

| Area | MarkdownUI | This port | Status |
|------|------------|-----------|--------|
| Parser | cmark-gfm | cmark-gfm via Core | ✅ |
| GFM tables / task lists / strikethrough / autolink | Yes | Yes | ✅ |
| Block + inline AST | Yes | Yes (same shape) | ✅ |
| Content DSL | Yes | Yes | ✅ |
| Theme values basic/gitHub/docC | ViewBuilder Theme | Pure values in Core | ✅ |
| ViewBuilder block styles | On `Theme` | `MarkdownViewStyles` (split API) | ✅ intentional |
| Image providers | Yes | Yes (default + local) | ✅ |
| Code highlighter | `AttributedString` | `[TextRun]` | ✅ shape differs |
| Soft break mode | Yes | Yes (`SoftBreak.Mode`) | ✅ |
| OpenURL | SwiftUI environment | `.onOpenURL` + SCUI `openURL` | ✅ |
| Table column alignment | Yes | Yes (frame alignment) | ✅ |
| Nested list markers | Yes | disc/circle/square; decimal/a/i | ✅ |
| Relative size (em/rem) | Yes | Yes → Int points for SCUI | ✅ |
| Inline images in text flow | Async image | Placeholder + `imageSource` | ⚠️ partial |
| True strikethrough paint | AttributedString | Combining long stroke (short runs) | ⚠️ approximate |
| HTML render | Limited | Monospaced passthrough | ⚠️ |
| Dark adaptive palettes | Asset pairs | Light-only value themes | ⚠️ |
| Selection / find-in-page | Platform text | Not supported | ❌ |

## Sendable / Swift 6 notes

- Core AST, themes, attributes: `Sendable` + value types.
- `AnyMarkdownBlockStyle`, `AnyMarkdownImageProvider`, `AnyCodeSyntaxHighlighter`,
  `MarkdownOpenURLAction`, `BlockConfiguration`: `@unchecked Sendable` because
  view builders / `AnyView` are `@MainActor` and not formally `Sendable`; only
  invoked on the main actor.
- `HTMLTag` uses `nonisolated(unsafe)` for a process-wide `NSRegularExpression`.
- cmark extension node types resolved via `dlsym` (Darwin/Linux) or
  `GetProcAddress` (Windows).

## Testing

| Target | Focus |
|--------|--------|
| `MarkdownCoreTests` | Parse/render, DSL builders, rewrite/collect, theme values, HTML tags |
| `MarkdownSCUITests` | View API, structure dumps, run styling, providers/highlighters, fixtures |

```bash
swift test --filter MarkdownCoreTests
swift test --filter MarkdownSCUITests
```

Fixtures: `Tests/MarkdownSCUITests/Fixtures/{basic,github}.md` and
`Fixtures/Markdown/`.

## Source layout

```
Sources/MarkdownCore/
  Parser/     BlockNode, InlineNode, MarkdownParser (cmark-gfm)
  DSL/        Blocks + Inlines result builders
  Theme/      MarkdownTheme, TextAttributes, FontProperties, RGBAColor, …
  Utility/    plainText, roman numerals, collect/rewrite helpers

Sources/MarkdownSCUI/
  Views/          Markdown, BlockViews, InlineTextView
  Theme/          SCUI bridges + MarkdownViewStyles
  Environment/    modifiers (theme, providers, onOpenURL, …)
  Extensibility/  ImageProvider, CodeSyntaxHighlighter
  Utility/        TextRun, InlineRunBuilder, StructureDump, attribute map
```
