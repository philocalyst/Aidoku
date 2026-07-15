# Aidoku SCUI Package Layout

Canonical **target graph** for the SwiftCrossUI monorepo. Legacy iOS targets remain
first-class; SCUI modules live under `Sources/<TargetName>/`.

## Target platforms

| Platform | Status | Notes |
|----------|--------|-------|
| **iOS** | ✅ in scope | Apple minima via `Package.swift` `platforms:`; SCUI + legacy UIKit dual track |
| **macOS** | ✅ in scope | AppKit DefaultBackend; Swift Bundler app `AidokuSCUIApp` |
| **Linux** | ✅ in scope | SPM + Gtk 4 DefaultBackend; domain modules need no Gtk |
| **Windows** | ✅ in scope | SPM + WinUI DefaultBackend; CI best-effort |
| **Android** | ❌ **out of scope** | Do **not** add `AndroidBackend` product deps or Android CI jobs |

> **SPM note:** `platforms:` only models Apple OS versions. Linux and Windows are
> first-class via SwiftPM without platform entries. Android is intentionally excluded.

> **Rule:** `Package.swift` must only declare targets whose directories exist on disk.
> Run `swift Scripts/merge-scui-package.swift` after agents create new `Sources/*` trees
> to regenerate the SCUI products/targets sections. See `Docs/IntegrationChecklist.md`.

---

## Layer overview

```
┌──────────────────────────────────────────────────────────────────────────┐
│  Apps                                                                    │
│  AidokuSCUIApp          AidokuApp (iOS exec)     Aidoku (macOS) exec     │
│  (iOS/macOS/Linux/Win)  (legacy)                 (legacy)                │
└───────────┬─────────────────────┬────────────────────────┬───────────────┘
            │                     │                        │
┌───────────▼──────────┐   ┌──────▼──────┐                 │
│ AidokuAppUI (SCUI)   │   │ Aidoku      │◄────────────────┘
│ MarkdownSCUI         │   │ (legacy fat │
│ AidokuReaderDesktop  │   │  library)   │
│ AidokuReaderApple ───┼───┤             │
│ AidokuServices       │   │             │
└───────────┬──────────┘   └──────▲──────┘
            │                     │ (unchanged external deps)
┌───────────▼──────────────────────────────────────────────────────────────┐
│  Reader / platform                                                       │
│  AidokuReaderKit · AidokuPlatform · AidokuUpscale                        │
└───────────┬──────────────────────────────────────────────────────────────┘
            │
┌───────────▼──────────────────────────────────────────────────────────────┐
│  Services                                                                │
│  AidokuPersistence · AidokuNetworking · AidokuImages · AidokuSources     │
│  AidokuTracking · AidokuDownloads · AidokuBackup · MarkdownCore          │
└───────────┬──────────────────────────────────────────────────────────────┘
            │
┌───────────▼──────────────────────────────────────────────────────────────┐
│  Foundation                                                              │
│  AidokuDomain                                                            │
└──────────────────────────────────────────────────────────────────────────┘
```

**Hard rules**

| Rule | Detail |
|------|--------|
| Domain purity | `AidokuDomain` has **no** package deps and **must not** import UI / SCUI |
| Services → Domain | All service targets depend on `AidokuDomain` only upward |
| Never Domain → UI | No UI package may be a dependency of Domain or services |
| Legacy isolation | `Aidoku` / `AidokuApp` / `Aidoku (macOS)` keep existing product deps; do not delete |
| Dual track | Production iOS ships from legacy targets until SCUI reader parity |
| No Android | Never link `AndroidBackend` or ship Android packaging for SCUI |

---

## On-disk status (scan `Sources/`)

| Target | Path | Status |
|--------|------|--------|
| `AidokuDomain` | `Sources/AidokuDomain` | **present** |
| `AidokuNetworking` | `Sources/AidokuNetworking` | **present** |
| `AidokuPlatform` | `Sources/AidokuPlatform` | **present** |
| `MarkdownCore` | `Sources/MarkdownCore` | **present** |
| `AidokuPersistence` | `Sources/AidokuPersistence` | **present** |
| `AidokuImages` | `Sources/AidokuImages` | **present** |
| `AidokuUpscale` | `Sources/AidokuUpscale` | **present** |
| `AidokuSources` | `Sources/AidokuSources` | **present** |
| `AidokuTracking` | `Sources/AidokuTracking` | **present** |
| `AidokuDownloads` | `Sources/AidokuDownloads` | **present** |
| `AidokuBackup` | `Sources/AidokuBackup` | **present** |
| `MarkdownSCUI` | `Sources/MarkdownSCUI` | **present** |
| `AidokuServices` | `Sources/AidokuServices` | **present** |
| `AidokuReaderKit` | `Sources/AidokuReaderKit` | **present** |
| `AidokuReaderApple` | `Sources/AidokuReaderApple` | **present** |
| `AidokuReaderDesktop` | `Sources/AidokuReaderDesktop` | **present** |
| `AidokuAppUI` | `Sources/AidokuAppUI` | **present** |
| `AidokuSCUIApp` | `Sources/AidokuSCUIApp` | **present** |
| `Aidoku` (legacy) | `Sources/Aidoku` | **present** |
| `AidokuApp` | `Sources/AidokuExec` | **present** |
| `Aidoku (macOS)` | `Sources/Aidoku_MacOS` | **present** |

Tests:

| Test target | Path | Depends on |
|-------------|------|------------|
| `AidokuDomainTests` | `Tests/AidokuDomainTests` | `AidokuDomain` |
| `AidokuNetworkingTests` | `Tests/AidokuNetworkingTests` | `AidokuNetworking` |
| `AidokuPlatformTests` | `Tests/AidokuPlatformTests` | `AidokuPlatform` |
| `MarkdownCoreTests` | `Tests/MarkdownCoreTests` | `MarkdownCore` |
| `AidokuPersistenceTests` | `Tests/AidokuPersistenceTests` | `AidokuPersistence` |
| `AidokuImagesTests` | `Tests/AidokuImagesTests` | `AidokuImages` |
| `AidokuUpscaleTests` | `Tests/AidokuUpscaleTests` | `AidokuUpscale` |
| `AidokuSourcesTests` | `Tests/AidokuSourcesTests` | `AidokuSources` |
| `AidokuTrackingTests` | `Tests/AidokuTrackingTests` | `AidokuTracking` |
| `AidokuDownloadsTests` | `Tests/AidokuDownloadsTests` | `AidokuDownloads` |
| `AidokuBackupTests` | `Tests/AidokuBackupTests` | `AidokuBackup` |
| `MarkdownSCUITests` | `Tests/MarkdownSCUITests` | `MarkdownSCUI` |
| `AidokuReaderKitTests` | `Tests/AidokuReaderKitTests` | `AidokuReaderKit` |
| `AidokuTests` (legacy) | `Sources/AidokuTests` | `Aidoku` |

---

## Target catalog (roles + edges)

### `AidokuDomain`

| | |
|--|--|
| **Role** | Pure Swift 6 identifiers, DTOs, filters, sorting math, `AppEvent` / `AppEventBus`, errors |
| **Path** | `Sources/AidokuDomain` |
| **Depends on** | _(none)_ |
| **External** | _(none)_ |
| **Used by** | Every SCUI service/UI package; eventually legacy may import selectively |
| **Swift mode** | v6 |
| **Platforms** | iOS / macOS / Linux / Windows |

### `AidokuPersistence`

| | |
|--|--|
| **Role** | GRDB library DB, migrations, repositories for library/history/settings |
| **Path** | `Sources/AidokuPersistence` |
| **Depends on** | `AidokuDomain` |
| **External** | `GRDB` |
| **Used by** | `AidokuTracking`, `AidokuDownloads`, `AidokuBackup`, `AidokuSources` (settings), `AidokuServices`, `AidokuSCUIApp` |
| **Swift mode** | v6 |
| **Platforms** | iOS / macOS / Linux / Windows |

### `AidokuNetworking`

| | |
|--|--|
| **Role** | Shared URLSession stack, request builders, Cloudflare/retry helpers (non-UI) |
| **Path** | `Sources/AidokuNetworking` |
| **Depends on** | `AidokuDomain` |
| **External** | `SwiftSoup` |
| **Used by** | `AidokuImages`, `AidokuSources`, `AidokuTracking`, `AidokuDownloads` |
| **Swift mode** | v6 |
| **Platforms** | iOS / macOS / Linux / Windows |

### `AidokuImages`

| | |
|--|--|
| **Role** | Image fetch/decode/cache pipeline; downsample/upscale hooks without UIKit types in public API |
| **Path** | `Sources/AidokuImages` |
| **Depends on** | `AidokuDomain`, `AidokuNetworking` |
| **External** | `SwiftCrossUI`, `ImageFormats` |
| **Used by** | `AidokuDownloads`, `AidokuReaderKit`, `AidokuAppUI` (covers) |
| **Swift mode** | v6 |
| **Platforms** | iOS / macOS / Linux / Windows |

### `AidokuSources`

| | |
|--|--|
| **Role** | Source install/list, WASM/local/Komga/Kavita/Suwayomi adapters, `SourceService` actor |
| **Path** | `Sources/AidokuSources` |
| **Depends on** | `AidokuDomain`, `AidokuNetworking`, `AidokuPlatform` |
| **Optional edges** | `AidokuPersistence` (source config) when present |
| **External** | `ZIPFoundation`, `SwiftSoup`; `AidokuRunner` / `Wasm3` gated carefully (legal: AidokuRunner not GPLv3) |
| **Used by** | `AidokuSCUIApp`, optionally `AidokuAppUI` view models |
| **Swift mode** | v6 |
| **Platforms** | iOS / macOS / Linux / Windows |

### `AidokuTracking`

| | |
|--|--|
| **Role** | AniList / MAL / etc. tracker clients + sync actor |
| **Path** | `Sources/AidokuTracking` |
| **Depends on** | `AidokuDomain`, `AidokuNetworking` |
| **Optional edges** | `AidokuPersistence` when present |
| **Used by** | `AidokuSCUIApp`, optionally `AidokuAppUI` |
| **Swift mode** | v6 |
| **Platforms** | iOS / macOS / Linux / Windows |

### `AidokuDownloads`

| | |
|--|--|
| **Role** | Download queue, disk cache, chapter page storage (actor-based; no `@MainActor` cache) |
| **Path** | `Sources/AidokuDownloads` |
| **Depends on** | `AidokuDomain`, `AidokuNetworking`, `AidokuImages` |
| **Optional edges** | `AidokuPersistence` when present |
| **Used by** | `AidokuSCUIApp`, `AidokuReaderKit` (offline pages) |
| **Swift mode** | v6 |
| **Platforms** | iOS / macOS / Linux / Windows |

### `AidokuBackup`

| | |
|--|--|
| **Role** | Export/import backup payloads (`.aib`), restore orchestration |
| **Path** | `Sources/AidokuBackup` |
| **Depends on** | `AidokuDomain`, `AidokuPersistence` |
| **External** | `ZIPFoundation` |
| **Used by** | `AidokuSCUIApp`, settings UI in `AidokuAppUI` |
| **Swift mode** | v6 |
| **Platforms** | iOS / macOS / Linux / Windows |

### `MarkdownCore`

| | |
|--|--|
| **Role** | Platform-agnostic markdown AST / plain rendering model (source descriptions, notes) |
| **Path** | `Sources/MarkdownCore` |
| **Depends on** | _(none)_ |
| **External** | `cmark-gfm`, `cmark-gfm-extensions` |
| **Used by** | `MarkdownSCUI`, `AidokuReaderKit` |
| **Swift mode** | v6 |
| **Platforms** | iOS / macOS / Linux / Windows |

### `MarkdownSCUI`

| | |
|--|--|
| **Role** | SwiftCrossUI views for `MarkdownCore` documents |
| **Path** | `Sources/MarkdownSCUI` |
| **Depends on** | `MarkdownCore` |
| **External** | `SwiftCrossUI`, `ImageFormats` |
| **Used by** | `AidokuAppUI`, `AidokuReaderDesktop` |
| **Swift mode** | v6 |
| **Platforms** | iOS / macOS / Linux / Windows |

### `AidokuReaderKit`

| | |
|--|--|
| **Role** | Reader state machine, page model, layout math, prefetcher interfaces — **no** UI framework |
| **Path** | `Sources/AidokuReaderKit` |
| **Depends on** | `AidokuDomain`, `AidokuImages`, `MarkdownCore` |
| **Optional edges** | `AidokuDownloads` when present |
| **Used by** | `AidokuReaderApple`, `AidokuReaderDesktop` |
| **Swift mode** | v6 |
| **Platforms** | iOS / macOS / Linux / Windows |

### `AidokuReaderApple`

| | |
|--|--|
| **Role** | UIKit / AppKit escape-hatch reader surfaces for Apple platforms (**no Texture**) |
| **Path** | `Sources/AidokuReaderApple` |
| **Depends on** | `AidokuReaderKit` |
| **External** | Platform frameworks |
| **Used by** | Legacy `Aidoku` integration path **or** hybrid SCUI host on iOS/macOS |
| **Swift mode** | v6 |
| **Platforms** | iOS / macOS (Apple only) |

### `AidokuReaderDesktop`

| | |
|--|--|
| **Role** | SwiftCrossUI reader chrome for desktop / multi-platform (AppKit / Gtk / WinUI representables) |
| **Path** | `Sources/AidokuReaderDesktop` |
| **Depends on** | `AidokuReaderKit`, `MarkdownSCUI` |
| **External** | `SwiftCrossUI` |
| **Used by** | `AidokuAppUI`, `AidokuSCUIApp` |
| **Swift mode** | v6 |
| **Platforms** | macOS / Linux / Windows (desktop); no Android |

### `AidokuPlatform`

| | |
|--|--|
| **Role** | Paths, keychain/key-value, file pickers bridges, sandbox dirs — thin platform façade |
| **Path** | `Sources/AidokuPlatform` |
| **Depends on** | `AidokuDomain` |
| **Used by** | `AidokuSources`, `AidokuAppUI`, `AidokuSCUIApp` |
| **Swift mode** | v6 |
| **Platforms** | iOS / macOS / Linux / Windows (Null fallbacks where OS lacks APIs) |

### `AidokuUpscale`

| | |
|--|--|
| **Role** | `UpscaleEngine` protocol + Null engine; CoreML engines gated to Apple |
| **Path** | `Sources/AidokuUpscale` |
| **Depends on** | _(none)_ |
| **Used by** | `AidokuServices`, `AidokuSCUIApp` |
| **Swift mode** | v6 |
| **Platforms** | protocol on all; CoreML on Apple only |

### `AidokuServices`

| | |
|--|--|
| **Role** | `AppEnvironment` composition root + service facades / in-memory previews |
| **Path** | `Sources/AidokuServices` |
| **Depends on** | `AidokuDomain` + present service modules |
| **Used by** | `AidokuSCUIApp`, optionally `AidokuAppUI` |
| **Swift mode** | v6 |
| **Platforms** | iOS / macOS / Linux / Windows |

### `AidokuAppUI`

| | |
|--|--|
| **Role** | SCUI shell: tabs, theme, library/browse/settings screens |
| **Path** | `Sources/AidokuAppUI` |
| **Depends on (always)** | `AidokuDomain`, product `SwiftCrossUI` |
| **Depends on (when present)** | `MarkdownSCUI`, `AidokuReaderDesktop`, `AidokuPlatform`, `AidokuImages`, `AidokuServices`, service modules |
| **Used by** | `AidokuSCUIApp` |
| **Swift mode** | v6 |
| **Platforms** | iOS / macOS / Linux / Windows |

### `AidokuSCUIApp`

| | |
|--|--|
| **Role** | `@main` composition root; `WindowGroup` + service wiring |
| **Path** | `Sources/AidokuSCUIApp` |
| **Depends on (always)** | `AidokuAppUI`, products `SwiftCrossUI`, `DefaultBackend` |
| **Depends on (when present)** | All service modules + `AidokuPlatform` + reader packages for wiring |
| **Product** | executable `AidokuSCUIApp` |
| **Swift mode** | v6 |
| **Platforms** | iOS / macOS / Linux / Windows via `DefaultBackend` (**never** `AndroidBackend`) |

### Legacy `Aidoku`

| | |
|--|--|
| **Role** | Existing production iOS library (UIKit + Shared) — **do not remove** |
| **Path** | `Sources/Aidoku` |
| **Depends on** | ZIPFoundation, Nuke, NukeUI, AsyncDisplayKit, MarkdownUI, AidokuRunner, Gifu, SwiftUIIntrospect, SwiftSoup, Wasm3 |
| **Product** | library `Aidoku` |
| **Notes** | May gradually depend on `AidokuDomain` later; never required for SCUI CI |
| **Platforms** | iOS (production), macOS experimental |

### Legacy `AidokuApp`

| | |
|--|--|
| **Role** | iOS executable entry (Swift Bundler / UIKit) |
| **Path** | `Sources/AidokuExec` |
| **Depends on** | `Aidoku` |
| **Product** | executable `AidokuApp` |

### Legacy `Aidoku (macOS)`

| | |
|--|--|
| **Role** | Experimental macOS SwiftUI shell |
| **Path** | `Sources/Aidoku_MacOS` |
| **Depends on** | AidokuRunner (current) |
| **Product** | executable `Aidoku (macOS)` |

---

## Complete dependency edge list

Directed edges mean **source depends on target** (`A → B` = A imports/links B).

### Foundation

| Edge |
|------|
| _(AidokuDomain has no internal edges)_ |

### Services → foundation / peers

| From | To |
|------|-----|
| `AidokuNetworking` | `AidokuDomain` |
| `AidokuPlatform` | `AidokuDomain` |
| `AidokuPersistence` | `AidokuDomain` |
| `AidokuImages` | `AidokuDomain` |
| `AidokuImages` | `AidokuNetworking` |
| `AidokuSources` | `AidokuDomain` |
| `AidokuSources` | `AidokuNetworking` |
| `AidokuSources` | `AidokuPlatform` |
| `AidokuSources` | `AidokuPersistence` _(optional when present)_ |
| `AidokuTracking` | `AidokuDomain` |
| `AidokuTracking` | `AidokuNetworking` |
| `AidokuTracking` | `AidokuPersistence` _(optional when present)_ |
| `AidokuDownloads` | `AidokuDomain` |
| `AidokuDownloads` | `AidokuNetworking` |
| `AidokuDownloads` | `AidokuImages` |
| `AidokuDownloads` | `AidokuPersistence` _(optional when present)_ |
| `AidokuBackup` | `AidokuDomain` |
| `AidokuBackup` | `AidokuPersistence` |
| `AidokuServices` | `AidokuDomain` + present service modules |
| `MarkdownCore` | _(none)_ |

### Reader / markdown UI

| From | To |
|------|-----|
| `MarkdownSCUI` | `MarkdownCore` |
| `AidokuReaderKit` | `AidokuDomain` |
| `AidokuReaderKit` | `AidokuImages` |
| `AidokuReaderKit` | `MarkdownCore` |
| `AidokuReaderKit` | `AidokuDownloads` _(optional when present)_ |
| `AidokuReaderApple` | `AidokuReaderKit` |
| `AidokuReaderDesktop` | `AidokuReaderKit` |
| `AidokuReaderDesktop` | `MarkdownSCUI` |

### App shell

| From | To |
|------|-----|
| `AidokuAppUI` | `AidokuDomain` |
| `AidokuAppUI` | `MarkdownSCUI` _(when present)_ |
| `AidokuAppUI` | `AidokuReaderDesktop` _(when present)_ |
| `AidokuAppUI` | `AidokuPlatform` _(when present)_ |
| `AidokuAppUI` | `AidokuImages` _(when present)_ |
| `AidokuAppUI` | `AidokuServices` _(when present)_ |
| `AidokuSCUIApp` | `AidokuAppUI` |
| `AidokuSCUIApp` | `AidokuDomain` _(when wiring events)_ |
| `AidokuSCUIApp` | each present service: Persistence, Networking, Images, Sources, Tracking, Downloads, Backup, Platform, ReaderDesktop, Services, Upscale |

### Legacy (unchanged)

| From | To |
|------|-----|
| `AidokuApp` | `Aidoku` |
| `AidokuTests` | `Aidoku` |
| `Aidoku (macOS)` | _(external AidokuRunner only today)_ |

### Forbidden edges

| Forbidden | Why |
|-----------|-----|
| `AidokuDomain` → any other Aidoku target | Domain purity |
| Any service → `AidokuAppUI` / `MarkdownSCUI` / `*Reader*` UI packages | Services stay headless |
| `MarkdownCore` → SCUI / UIKit | Core stays platform-agnostic |
| `AidokuReaderKit` → `SwiftCrossUI` / UIKit | Kit stays headless |
| Deleting / renaming legacy `Aidoku` product edges for SCUI work | Dual-track shipping |
| Any target → `AndroidBackend` | Android out of scope |

---

## External package matrix

| Package | Used by (current) | Used by (SCUI) |
|---------|-------------------|----------------|
| `swift-cross-ui` → `SwiftCrossUI`, `DefaultBackend` | `AidokuAppUI`, `AidokuSCUIApp` | `MarkdownSCUI`, `AidokuReaderDesktop`, `AidokuImages` |
| `ZIPFoundation` | legacy `Aidoku` | `AidokuBackup`, `AidokuSources` |
| `Nuke` / `NukeUI` | legacy `Aidoku` | optional Apple images path only |
| `Texture` / `AsyncDisplayKit` | legacy `Aidoku` | **not** SCUI (`AidokuReaderApple` is Texture-free) |
| `swift-markdown-ui` | legacy `Aidoku` | _not_ SCUI path (`MarkdownCore`/`MarkdownSCUI` instead) |
| `AidokuRunner` | legacy `Aidoku`, `Aidoku (macOS)` | gated `AidokuSources` (license note) |
| `Gifu` | legacy `Aidoku` | — |
| `swiftui-introspect` | legacy `Aidoku` | — |
| `SwiftSoup` | legacy `Aidoku` | `AidokuNetworking`, `AidokuSources` |
| `Wasm3` | legacy `Aidoku` | optional `AidokuSources` |
| `GRDB` | — | `AidokuPersistence` |
| `swift-cmark` | — | `MarkdownCore` |
| `swift-image-formats` | — | `AidokuImages`, `MarkdownSCUI` |
| `AndroidBackend` | — | **forbidden** |

---

## Products surface

| Product | Type | Targets | When |
|---------|------|---------|------|
| `AidokuDomain` | library | `AidokuDomain` | now |
| `AidokuNetworking` | library | `AidokuNetworking` | now |
| `AidokuPlatform` | library | `AidokuPlatform` | now |
| `MarkdownCore` | library | `MarkdownCore` | now |
| `AidokuPersistence` | library | `AidokuPersistence` | now |
| `AidokuImages` | library | `AidokuImages` | now |
| `AidokuUpscale` | library | `AidokuUpscale` | now |
| `AidokuSources` | library | `AidokuSources` | now |
| `AidokuTracking` | library | `AidokuTracking` | now |
| `AidokuDownloads` | library | `AidokuDownloads` | now |
| `AidokuBackup` | library | `AidokuBackup` | now |
| `MarkdownSCUI` | library | `MarkdownSCUI` | now |
| `AidokuServices` | library | `AidokuServices` | now |
| `AidokuReaderKit` | library | `AidokuReaderKit` | now |
| `AidokuReaderApple` | library | `AidokuReaderApple` | now |
| `AidokuReaderDesktop` | library | `AidokuReaderDesktop` | now |
| `AidokuAppUI` | library | `AidokuAppUI` | now |
| `AidokuSCUIApp` | executable | `AidokuSCUIApp` | now |
| `Aidoku` | library | `Aidoku` | now (legacy) |
| `AidokuApp` | executable | `AidokuApp` | now (legacy; Bundler) |
| `Aidoku (macOS)` | executable | `Aidoku (macOS)` | now (legacy; Bundler) |

---

## CI mapping

| Job | OS | Builds / tests |
|-----|----|----------------|
| `domain-macos` | macOS | Domain + pure services; merge-script `--check`; AndroidBackend guard |
| `domain-linux` | Ubuntu (+ Swift 6) | Domain + pure services (Gtk **not** required) |
| `domain-windows` | Windows | Domain (best-effort / `continue-on-error`) |
| `scui-macos` | macOS | `AidokuAppUI`, `AidokuSCUIApp` via DefaultBackend/AppKit |
| `scui-linux-gtk` | Ubuntu + Gtk 4 | `AidokuSCUIApp` when Linux backend deps available |
| `scui-windows` | Windows | resolve + domain/platform; SCUI product best-effort |
| _(none)_ | Android | **no job** — out of scope |

Domain tests must stay free of SCUI / Gtk so Linux (and Windows) CI can always gate pure logic.

---

## Merge workflow (short)

1. Agent creates `Sources/<Target>/` (+ optional `Tests/<Target>Tests/`).
2. Agent does **not** hand-edit unrelated legacy targets.
3. Run `swift Scripts/merge-scui-package.swift` (optionally `--write`) to refresh markers in `Package.swift`.
4. Follow `Docs/IntegrationChecklist.md` before merge.
5. Confirm no `AndroidBackend` product edges and platforms remain iOS/macOS/Linux/Windows.
