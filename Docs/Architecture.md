# Aidoku Cross-Platform Architecture

This document summarizes the **SwiftCrossUI + Swift 6** architecture introduced on
`feature/scui-port`. See the full migration plan for exhaustive detail.

## Target platforms

| Platform | In scope | Backend / notes |
|----------|----------|-----------------|
| **iOS** | ✅ | UIKit DefaultBackend (SCUI) + legacy UIKit production app |
| **macOS** | ✅ | AppKit DefaultBackend; Bundler product `AidokuSCUIApp` |
| **Linux** | ✅ | Gtk 4 DefaultBackend via SPM |
| **Windows** | ✅ | WinUI DefaultBackend via SPM |
| **Android** | ❌ **out of scope** | Do not add `AndroidBackend`, Android packaging, or Android CI |

SPM `platforms:` declares Apple minima (`.macOS(.v13)`, `.iOS(.v16)`). Linux and Windows
are supported by SwiftPM without platform entries; they are first-class for SCUI modules.

## Principles

1. **Domain & I/O are shared** — pure Swift 6, `Sendable` value types, actors for services.
2. **UI shell is SwiftCrossUI** — one declarative tree for iOS, macOS, Windows, Linux.
3. **Escape hatches for performance surfaces** — reader, CF WebView, pickers use per-backend Representables (UIKit/AppKit/Gtk/WinUI — not Android).
4. **Never block the cooperative thread pool** — no semaphores on actors; legacy Wasm gets a dedicated executor.

## Package map (Phase 0+)

| Target | Role |
|--------|------|
| `AidokuDomain` | Identifiers, DTOs, pure math, `AppEventBus` |
| `AidokuNetworking` | URLSession stack / CF detect |
| `AidokuPlatform` | Paths, keychain, sandbox façade (all OS) |
| `AidokuPersistence` | GRDB repositories |
| `AidokuImages` | Image pipeline + CachedAsyncImage |
| `AidokuSources` | SourceService + hosts + builtins |
| `AidokuTracking` | Tracker clients + sync |
| `AidokuDownloads` | Download queue + disk cache |
| `AidokuBackup` | Backup export / import |
| `MarkdownCore` / `MarkdownSCUI` | Platform-agnostic markdown + SCUI views |
| `AidokuReaderKit` | Headless reader state |
| `AidokuReaderApple` | UIKit/AppKit escape hatch (no Texture) |
| `AidokuReaderDesktop` | Desktop chrome (AppKit/Gtk/WinUI) |
| `AidokuUpscale` | UpscaleEngine + Null/CoreML |
| `AidokuServices` | AppEnvironment composition root |
| `AidokuAppUI` | SCUI views / theme / screens |
| `AidokuSCUIApp` | `@main` SCUI executable (`DefaultBackend` only) |
| `Aidoku` (legacy) | Existing iOS fat library — still ships production iOS |
| `AidokuApp` | Existing iOS entry (UIKit) |

**Full target graph + dependency edges:** [`Docs/PackageLayout.md`](./PackageLayout.md)  
**Merge checklist:** [`Docs/IntegrationChecklist.md`](./IntegrationChecklist.md)  
**Regenerate Package.swift SCUI sections:** `swift Scripts/merge-scui-package.swift --write`

## Dependency rule

```
AidokuSCUIApp → AidokuAppUI → AidokuDomain
Services → Domain
Never: Domain → UI
Never: * → AndroidBackend
```

## Event bus

Prefer `AppEvent` / `AppEventBus` over `NotificationCenter` for new code.

## Dual track

Keep shipping the UIKit iOS app from existing targets until SCUI reaches reader parity.
Develop the port on `feature/scui-port`.

## Legal note

`AidokuRunner` is source-available (not GPLv3). Redistribution of Windows/Linux binaries
requires an exception from Skittyblock before public multi-platform release.
