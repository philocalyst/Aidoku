//
//  WindowsNotificationService.swift
//  AidokuPlatform
//
//  Windows toast protocol + PowerShell balloon backend for desktop toasts.
//

import Foundation

/// Backend protocol for Windows toast notifications (WinRT `ToastNotificationManager`, etc.).
public protocol WindowsToastBackend: Sendable {
    func showToast(title: String, body: String, identifier: String) async throws
    func dismiss(identifiers: [String]) async
    func dismissAll() async
}

/// No-op toast backend that records posts for tests.
public actor NullWindowsToastBackend: WindowsToastBackend {
    public private(set) var toasts: [(title: String, body: String, identifier: String)] = []

    public init() {}

    public func showToast(title: String, body: String, identifier: String) async throws {
        toasts.append((title, body, identifier))
    }

    public func dismiss(identifiers: [String]) async {
        toasts.removeAll { identifiers.contains($0.identifier) }
    }

    public func dismissAll() async {
        toasts.removeAll()
    }
}

/// PowerShell balloon-tip backend using `System.Windows.Forms.NotifyIcon`.
///
/// Suitable as a default until a WinRT ToastNotificationManager backend is injected.
public struct PowerShellWindowsToastBackend: WindowsToastBackend {
    public init() {}

    public func showToast(title: String, body: String, identifier: String) async throws {
#if os(Windows)
        let script = """
        Add-Type -AssemblyName System.Windows.Forms
        $n = New-Object System.Windows.Forms.NotifyIcon
        $n.Icon = [System.Drawing.SystemIcons]::Information
        $n.BalloonTipTitle = '\(escape(title))'
        $n.BalloonTipText = '\(escape(body))'
        $n.BalloonTipIcon = [System.Windows.Forms.ToolTipIcon]::Info
        $n.Visible = $true
        $n.ShowBalloonTip(4000)
        Start-Sleep -Milliseconds 4500
        $n.Dispose()
        """
        _ = try await runPowerShell(script)
#else
        throw PlatformError.unsupported("PowerShellWindowsToastBackend requires Windows")
#endif
    }

    public func dismiss(identifiers: [String]) async {
        // Balloon tips are transient; nothing to dismiss.
        _ = identifiers
    }

    public func dismissAll() async {}

    private func escape(_ value: String) -> String {
        value
            .replacingOccurrences(of: "'", with: "''")
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
    }

#if os(Windows)
    private func runPowerShell(_ script: String) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "powershell.exe")
            process.arguments = [
                "-NoProfile",
                "-NonInteractive",
                "-ExecutionPolicy", "Bypass",
                "-Command", script,
            ]
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = Pipe()
            do {
                try process.run()
            } catch {
                continuation.resume(throwing: PlatformError.io(error.localizedDescription))
                return
            }
            process.terminationHandler = { proc in
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                let text = String(data: data, encoding: .utf8) ?? ""
                if proc.terminationStatus == 0 {
                    continuation.resume(returning: text)
                } else {
                    continuation.resume(throwing: PlatformError.io("powershell toast exited \(proc.terminationStatus)"))
                }
            }
        }
    }
#endif
}

/// Windows notification service that delegates to a ``WindowsToastBackend``.
public actor WindowsNotificationService: NotificationService {
    private let toast: any WindowsToastBackend
    public private(set) var authorizationGranted: Bool

    public init(
        toast: (any WindowsToastBackend)? = nil,
        authorizationGranted: Bool = true
    ) {
#if os(Windows)
        self.toast = toast ?? PowerShellWindowsToastBackend()
#else
        self.toast = toast ?? NullWindowsToastBackend()
#endif
        self.authorizationGranted = authorizationGranted
    }

    public func requestAuthorization() async -> Bool {
        authorizationGranted = true
        return true
    }

    public func isAuthorized() async -> Bool {
        authorizationGranted
    }

    public func post(_ notification: ChapterNotification) async throws {
        guard authorizationGranted else {
            throw PlatformError.authorizationDenied
        }
        try await toast.showToast(
            title: notification.title,
            body: notification.body,
            identifier: notification.identifier
        )
    }

    public func postBatch(identifier: String, title: String, body: String) async throws {
        try await post(
            ChapterNotification(identifier: identifier, title: title, body: body)
        )
    }

    public func removePending(identifiers: [String]) async {
        await toast.dismiss(identifiers: identifiers)
    }

    public func removeDelivered(identifiers: [String]) async {
        await toast.dismiss(identifiers: identifiers)
    }

    public func removeAll() async {
        await toast.dismissAll()
    }
}
