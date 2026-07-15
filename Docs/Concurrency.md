# Concurrency Guidelines (Swift 6)

## Rules

1. All new packages use `swiftLanguageModes: [.v6]`.
2. Mutable shared state lives in **actors**.
3. Types crossing isolation boundaries are **`Sendable`**.
4. UI types / view models are **`@MainActor`**.
5. **No** `DispatchSemaphore.wait` on the cooperative pool.
6. **No** new `BlockingTask` usages; delete when migrating call sites.
7. ViewModels store `Task` handles and **cancel** on re-entry / disappear.
8. Cross-layer signals use **`AsyncStream`** (`AppEventBus`), not `NotificationCenter`.

## Known legacy hazards (still in Shared/)

| Hazard | Location | Mitigation plan |
|--------|----------|-----------------|
| WasmNet semaphore | `Shared/Wasm/Imports/WasmNet.swift` | Dedicated executor per legacy source |
| BlockingTask | Nuke processors, UA | Move to async ImageLoader |
| Unisolated SourceManager | `SourceManager.swift` | `SourceService` actor |
| DownloadCache @MainActor | Downloads | Move to actor |
| Busy-wait loop | DownloadQueue BG | AsyncStream / sleep |

## Actor map (target)

See migration plan §10.2. Phase 0 lands `AppEventBus` only.
