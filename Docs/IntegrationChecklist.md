# Integration Checklist — SCUI Monorepo

Use this when merging agent outputs into the Aidoku SCUI monorepo. Goal: land
new modules under `Sources/` without breaking legacy iOS targets or declaring
dependencies on code that is not on disk yet.

Canonical graph: [`Docs/PackageLayout.md`](./PackageLayout.md)  
Package generator: `swift Scripts/merge-scui-package.swift`

---

## Before you merge an agent PR / patch

### 1. Scope check

- [ ] Change only touches allowed areas for this integration track:
  - `Sources/<NewModule>/`, `Tests/<NewModule>Tests/`
  - `Package.swift` **SCUI marker sections only** (or via merge script)
  - `Docs/`, `Scripts/`, `.github/workflows/scui-ci.yml`, `Bundler.toml` as needed
- [ ] **No** deletions of legacy targets: `Aidoku`, `AidokuApp`, `Aidoku (macOS)`, `AidokuTests`
- [ ] **No** domain/business logic dumped into unrelated packages (e.g. no GRDB in `AidokuAppUI`)
- [ ] **No** `AidokuDomain` imports of UI / SCUI / UIKit / AppKit / Gtk

### 2. Directory layout

- [ ] Module path is exactly `Sources/<TargetName>/` (name matches catalog in PackageLayout)
- [ ] At least one `.swift` file exists (empty dirs must not be declared as targets)
- [ ] Tests live under `Tests/<TargetName>Tests/` when applicable
- [ ] Public API is intentional (`public` types for cross-module use)
- [ ] New code uses Swift 6 (`Sendable`, actors, no cooperative-pool blocking)

### 3. Dependency edges

- [ ] Edges match [`Docs/PackageLayout.md`](./PackageLayout.md)
- [ ] No forbidden edges (Domain → UI, service → UI package, ReaderKit → SwiftCrossUI)
- [ ] Optional edges only linked when both modules exist (merge script handles this)
- [ ] External products (GRDB, ZIPFoundation, SwiftCrossUI, …) only referenced if the package dependency is declared

### 4. Refresh `Package.swift`

```bash
# Preview what will be declared
swift Scripts/merge-scui-package.swift

# Apply marker regeneration
swift Scripts/merge-scui-package.swift --write

# CI-equivalent freshness check
swift Scripts/merge-scui-package.swift --check
```

- [ ] `--check` exits 0 after write
- [ ] Legacy product/target blocks below the SCUI markers are untouched
- [ ] No hand-edited target for a directory that does not exist

### 5. Local verify

Minimum (always):

```bash
swift package resolve
swift build --target AidokuDomain
swift test --filter AidokuDomainTests
```

When SCUI UI packages changed:

```bash
swift build --target AidokuAppUI
swift build --product AidokuSCUIApp
```

When a new service module landed:

```bash
swift build --target <NewModule>
# if tests exist:
swift test --filter <NewModule>Tests
```

Legacy smoke (do **not** break; full iOS build may still be Xcode/Bundler):

- [ ] `Package.swift` still lists `Aidoku`, `AidokuApp`, `Aidoku (macOS)`, `AidokuTests`
- [ ] `Bundler.toml` still has `AidokuApp` and `Aidoku (macOS)` entries

### 6. Bundler / products

- [ ] If a new **shippable** executable product appears, add/adjust `[apps.'…']` in `Bundler.toml`
- [ ] `AidokuSCUIApp` entry remains alongside legacy apps (cross-platform shell)
- [ ] Do not repoint production iOS `AidokuApp` product at SCUI until parity decision

### 7. CI expectations

| Change type | Must pass |
|-------------|-----------|
| Domain / pure services | `domain-macos`, `domain-linux` in `scui-ci.yml` |
| AppUI / SCUIApp | + `scui-macos` |
| Gtk-sensitive desktop | `scui-linux-gtk` domain gate hard; full Gtk app build may be `continue-on-error` until stable |
| Legacy UIKit only | existing lint/nightly paths; SCUI workflow path filters may not run |

- [ ] Workflow path filters include any new `Sources/<Module>/**` glob if not already covered
- [ ] No CI job deletes or skips legacy nightly scheme as part of SCUI work

### 8. Docs

- [ ] If the **graph** changes (new edge, renamed module), update `Docs/PackageLayout.md`
- [ ] If concurrency rules change, update `Docs/Concurrency.md`
- [ ] High-level phase notes: `Docs/Architecture.md`

### 9. Legal / redistribution

- [ ] `AidokuRunner` remains source-available — do not ship Windows/Linux binaries publicly without Skittyblock exception
- [ ] Prefer isolating Runner/Wasm to `AidokuSources` adapters, not Domain

---

## Agent output merge matrix

| Agent delivered | Integrate how | Run after |
|-----------------|---------------|-----------|
| `Sources/AidokuDomain` changes | already in Package | domain tests |
| `Sources/AidokuPersistence` + GRDB usage | create dir → `merge-scui-package.swift --write` (pulls GRDB gated dep) | build Persistence + domain |
| `Sources/AidokuNetworking` | merge script | build Networking |
| `Sources/AidokuImages` | needs Networking present first | build Images |
| `Sources/AidokuSources` | needs Networking + Platform | build Sources |
| `Sources/AidokuTracking` | needs Networking (+ Persistence optional) | build Tracking |
| `Sources/AidokuDownloads` | needs Networking + Images | build Downloads |
| `Sources/AidokuBackup` | needs Persistence | build Backup |
| `Sources/MarkdownCore` | leaf module | build MarkdownCore |
| `Sources/MarkdownSCUI` | needs MarkdownCore | build MarkdownSCUI |
| `Sources/AidokuReaderKit` | needs Domain + Images + MarkdownCore | build ReaderKit |
| `Sources/AidokuReaderApple` | needs ReaderKit | build ReaderApple (Apple only) |
| `Sources/AidokuReaderDesktop` | needs ReaderKit + MarkdownSCUI | build ReaderDesktop |
| `Sources/AidokuPlatform` | leaf under Domain | build Platform |
| `Sources/AidokuAppUI` screens | optional deps auto-linked when present | build AppUI + SCUIApp |
| Composition wiring | `Sources/AidokuSCUIApp` only | build product `AidokuSCUIApp` |
| Legacy iOS fixes | `Sources/Aidoku` / Bundler iOS app | **do not** strip SCUI markers |

If a module’s **required** deps are missing, the merge script **skips** declaring that target and prints a warning — create deps first or land stubs.

---

## Forbidden “quick fixes”

| Don’t | Do instead |
|-------|------------|
| Delete legacy `Aidoku` target to fix resolve | Fix SCUI section / gated deps only |
| Add all planned targets empty for “completeness” | Only declare present dirs |
| Put ViewModels that need GRDB inside Domain | Persistence or AppUI + injection |
| Copy `Shared/` wholesale into Domain | Extract DTOs deliberately |
| Block cooperative pool (`DispatchSemaphore.wait`) in new actors | See `Docs/Concurrency.md` |
| Hand-edit generated marker bodies and forget the script | Always re-run `--write` / `--check` |

---

## Sign-off template

```
Module(s): _______________
Package.swift: merge-scui-package --check OK
Domain tests: OK / n/a
SCUI build: OK / n/a
Legacy targets intact: YES
PackageLayout updated: YES / n/a
Legal (Runner): n/a / reviewed
```
