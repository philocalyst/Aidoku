# SCUI Port Swarm Status

**Branch:** `feature/scui-port`  
**Updated:** 2026-07-15  

## Target platforms

| Platform | Status | Backend |
|----------|--------|---------|
| **iOS / iPadOS** | In scope | UIKitBackend + AidokuReaderApple |
| **macOS** | In scope | AppKitBackend + AidokuReaderApple |
| **Linux** | In scope | GtkBackend + AidokuReaderDesktop |
| **Windows** | In scope | WinUIBackend + AidokuReaderDesktop |
| **Android** | **OUT OF SCOPE** | No AndroidBackend product deps; CI guards forbid them |

## Implementation waves (research + implement only — no agent builds)

### Wave A — foundation packages
MarkdownCore (full cmark), MarkdownSCUI, Domain, Persistence, Networking, Images, Sources, Tracking, Downloads, Backup, Platform, Upscale, Services, Reader*, AppUI shell.

### Wave B — completion (this session)
| Agent | Result |
|-------|--------|
| DomainShim removal | Sources uses real `AidokuDomain`; empty shim files deleted |
| Markdown integration | AppUI descriptions use `MarkdownSCUI.Markdown`; themes basic/gitHub/docC |
| Services Live stack | `LiveServiceStack` + bridges to GRDB/Network/Sources/Downloads/Trackers |
| AppUI live wiring | `LiveServiceBridge`, CachedAsyncImage covers, full screen tree |
| Reader + Platform multi-OS | UIKit/AppKit/Gtk/WinUI selection; Windows toast/file picker; **no Android** |
| Package/CI/docs | merge script strips AndroidBackend; CI jobs for macOS/Linux/Windows |

## Module inventory (~478 SCUI Swift files)

AidokuDomain, AidokuNetworking, AidokuPlatform, MarkdownCore, AidokuPersistence, AidokuImages, AidokuUpscale, AidokuSources, AidokuTracking, AidokuDownloads, AidokuBackup, MarkdownSCUI, AidokuServices, AidokuReaderKit, AidokuReaderApple, AidokuReaderDesktop, AidokuAppUI, AidokuSCUIApp.

## Explicitly dropped

- CloudKit / iCloud sync as cross-platform requirement  
- Texture / AsyncDisplayKit  
- Nuke as cross-platform image stack  
- Android / AndroidBackend / AndroidKit  

## How to verify (when you choose to build)

```bash
swift Scripts/merge-scui-package.swift --write
swift Scripts/merge-scui-package.swift --check
# No Android product edges:
! grep -E 'product\(.*AndroidBackend' Package.swift

swift build --target AidokuDomain
swift test --filter AidokuDomainTests
swift build --target MarkdownCore
swift build --product AidokuSCUIApp
```

CI: `.github/workflows/scui-ci.yml` (domain + SCUI on macOS/Linux; Windows best-effort).
