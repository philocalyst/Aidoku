# Aidoku Platform Adapters

Cross-platform adapters live in `Sources/AidokuPlatform/`. They isolate OS-specific I/O
(file dialogs, notifications, keychain, biometrics, background tasks, OAuth browser
sessions, and challenge WebViews) behind small `Sendable` protocols so domain services and
SwiftCrossUI shells stay portable.

> **No CloudKit.** iCloud / CloudKit is intentionally out of scope for this layer.

## Package layout

| Path | Role |
|------|------|
| `Sources/AidokuPlatform/` | Protocols + Null + platform implementations |
| `Tests/AidokuPlatformTests/` | Unit tests for Null / file / PIN / timer paths |
| `Docs/PlatformAdapters.md` | This matrix |

Wire the target in `Package.swift` when ready:

```swift
.target(
    name: "AidokuPlatform",
    path: "Sources/AidokuPlatform",
    swiftSettings: [.swiftLanguageMode(.v6)]
),
.testTarget(
    name: "AidokuPlatformTests",
    dependencies: ["AidokuPlatform"],
    path: "Tests/AidokuPlatformTests",
    swiftSettings: [.swiftLanguageMode(.v6)]
)
```

## Composition root

```swift
// Tests / headless
let services = PlatformServices.null()

// App launch (main actor)
let services = PlatformServices.live()
```

`PlatformServices` bundles:

| Property | Protocol |
|----------|----------|
| `paths` | `AppPaths` value |
| `filePicker` | `FilePickingService` |
| `notifications` | `NotificationService` |
| `appLock` | `AppLockService` |
| `backgroundRefresh` | `BackgroundRefreshService` |
| `openURL` | `OpenURLService` |
| `revealFile` | `RevealFileService` |
| `secureStore` | `SecureStore` |
| `oauth` | `OAuthSessionService` |
| `challengeWebView` | `ChallengeWebViewHosting` |

Every protocol has a **Null** implementation for tests and at least one **real** backend where the OS allows it.

---

## OS capability matrix

Legend: ✅ real · 🟡 partial / optional tool · ⬜ stub ready · ❌ not applicable

| Adapter | iOS | macOS | Linux | Windows |
|---------|-----|-------|-------|---------|
| **FilePicking** | ✅ `UIDocumentPicker` | ✅ `NSOpenPanel` / `NSSavePanel` | 🟡 `zenity` / `kdialog` | ⬜ `WindowsFileDialogBackend` |
| **Security-scoped access** | ✅ bookmarks + scope | ✅ bookmarks + scope | ❌ (paths are real FS) | ❌ |
| **NotificationService** | ✅ `UserNotifications` | ✅ `UserNotifications` | 🟡 `notify-send` | ⬜ `WindowsToastBackend` |
| **AppLock biometrics** | ✅ `LocalAuthentication` | ✅ `LocalAuthentication` | ❌ | ❌ |
| **AppLock PIN** | ✅ via SecureStore | ✅ via SecureStore | ✅ via SecureStore | ✅ via SecureStore |
| **BackgroundRefresh** | ✅ `BGTaskScheduler` + timer fallback | 🟡 Timer (`Task.sleep`) | 🟡 Timer | 🟡 Timer |
| **OpenURL** | ✅ `UIApplication` | ✅ `NSWorkspace` | 🟡 `xdg-open` | 🟡 `cmd start` |
| **RevealFile** | 🟡 share sheet | ✅ Finder select | 🟡 `xdg-open` parent | 🟡 `explorer /select` |
| **SecureStore** | ✅ Keychain | ✅ Keychain | 🟡 encrypted file | 🟡 encrypted file |
| **OAuthSession** | ✅ `ASWebAuthenticationSession` | ✅ `ASWebAuthenticationSession` | 🟡 browser + deep link | 🟡 browser + deep link |
| **Challenge WebView** | ✅ `WKWebView` | ✅ `WKWebView` | ❌ Null / unsupported | ❌ Null / unsupported |
| **Paths** | ✅ FileManager | ✅ FileManager | ✅ FileManager / XDG | ✅ FileManager |

---

## Adapter notes

### 1. FilePicking

- **Protocol:** `FilePickingService`
- **API:** multi open, save, `withSecurityScopedAccess`
- **Apple:** security-scoped URLs (`requiresSecurityScope: true`); helpers in `SecurityScopedAccess` for bookmark create/resolve
- **Linux:** shells out to `zenity` or `kdialog` when on `PATH`
- **Windows:** inject `WindowsFileDialogBackend` (COM / WinUI) — default is null stub

### 2. NotificationService

- **Protocol:** `NotificationService` + `ChapterNotification` payload (aligned with legacy `NotificationManager`)
- **Apple:** `#if canImport(UserNotifications)` → `AppleNotificationService`
- **Linux:** `LinuxNotificationService` optional `notify-send`
- **Windows:** `WindowsNotificationService` + `WindowsToastBackend` (toast protocol ready)

### 3. AppLockService

- **Biometrics:** `BiometricAppLockService` when `LocalAuthentication` imports
- **PIN:** `PINAppLockService` stores salted SHA-256 (CryptoKit) in `SecureStore`
- **Factory:** `AppLockServiceFactory.live` prefers biometrics, else PIN

### 4. BackgroundRefresh

- **Protocol:** `BackgroundRefreshService` with `BackgroundTaskIdentifier` / `BackgroundRefreshRequest`
- **Apple (iOS/tvOS/visionOS):** `AppleBackgroundRefreshService` registers `BGAppRefreshTaskRequest`, falls back to timer on submit failure
- **Else:** `TimerBackgroundRefreshService` using cooperative `Task.sleep` (no thread blocking)

### 5. OpenURL / RevealFile

- Thin protocols with UIKit / AppKit / `Process` backends
- Factories: `OpenURLServiceFactory`, `RevealFileServiceFactory`

### 6. SecureStore

| Backend | When |
|---------|------|
| `KeychainSecureStore` | `#if canImport(Security)` on Apple OSes |
| `FileEncryptedSecureStore` | Linux / Windows / fallback |
| `NullSecureStore` | Tests |

**File encryption model**

- With **CryptoKit**: AES-GCM, 256-bit master key file (mode `0600` on POSIX)
- Without CryptoKit: versioned blob + restrictive permissions only  
  → For production Linux/Windows, depend on [`swift-crypto`](https://github.com/apple/swift-crypto) so CryptoKit APIs are available

### 7. Paths

`AppPaths.default(bundleIdentifier:)` resolves:

- Application Support (`…/Application Support/<bundleId>` or XDG)
- Documents
- Caches (`…/Caches/<bundleId>`)
- Temporary

Creates directories on demand. `supportSubdirectory` / `cachesSubdirectory` helpers included.

### 8. OAuthSession

| Backend | Behavior |
|---------|----------|
| `AppleOAuthSession` | `ASWebAuthenticationSession` + presentation anchor |
| `CallbackOAuthSession` | `OpenURLService` + `fulfill(callback:)` from deep link |
| `NullOAuthSession` | Canned callback for tests |

On Linux/Windows, open the system browser and complete the flow when the custom URL scheme hits the app:

```swift
await callbackSession.fulfill(callback: incomingURL)
```

### 9. Challenge WebView

- **Protocol:** `ChallengeWebViewHosting`
- **Apple:** `AppleChallengeWebView` (`WKWebView`, optional visible UI)
- **Non-Apple:** `NullChallengeWebView` / factory returns unsupported error — embed a platform WebView backend later if needed

Cookies are snapshotted as Sendable `ChallengeCookie` values (not live `HTTPCookie` across isolation).

---

## Compile-time switches

Adapters use `#if os(...)` and `#if canImport(...)` extensively:

| Flag | Typical use |
|------|-------------|
| `os(iOS)` / `os(macOS)` / `os(Linux)` / `os(Windows)` | Panel / Process / BGTask selection |
| `canImport(UserNotifications)` | Apple notifications |
| `canImport(LocalAuthentication)` | Biometrics |
| `canImport(BackgroundTasks)` | BGTaskScheduler |
| `canImport(AuthenticationServices)` | ASWebAuthenticationSession |
| `canImport(WebKit)` | WKWebView challenges |
| `canImport(Security)` | Keychain |
| `canImport(CryptoKit)` | AES-GCM + SHA-256 |

---

## Swift 6 concurrency

- Protocols are `Sendable`
- Stateful backends are `actor`s or `@MainActor` UI types with `@unchecked Sendable` where UIKit/AppKit require classes
- No semaphores; OAuth / pickers use `CheckedContinuation`
- Background work uses `Task.sleep`, never `Thread.sleep` on the cooperative pool

---

## Testing

`Tests/AidokuPlatformTests` cover:

- Path creation
- Null + file secure stores
- PIN lock hash/verify
- Null notifications / OAuth / challenge host
- Timer + Null background refresh
- File picker null behavior + security-scoped helper
- Callback OAuth fulfill / cancel

UI-bound Apple panels and real Keychain entries are not exercised in unit tests.
