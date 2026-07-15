//
//  LinuxNotificationService.swift
//  AidokuPlatform
//
//  Optional `notify-send` desktop notifications on Linux.
//

import Foundation

/// Linux notification service using `notify-send` when available.
public actor LinuxNotificationService: NotificationService {
    public private(set) var authorizationGranted: Bool
    private let preferNotifySend: Bool
    private var postedIdentifiers: Set<String> = []

    public init(authorizationGranted: Bool = true, preferNotifySend: Bool = true) {
        self.authorizationGranted = authorizationGranted
        self.preferNotifySend = preferNotifySend
    }

    public func requestAuthorization() async -> Bool {
        authorizationGranted = true
        return authorizationGranted
    }

    public func isAuthorized() async -> Bool {
        authorizationGranted
    }

    public func post(_ notification: ChapterNotification) async throws {
        guard authorizationGranted else {
            throw PlatformError.authorizationDenied
        }
        postedIdentifiers.insert(notification.identifier)

#if os(Linux)
        if preferNotifySend, isExecutableOnPath("notify-send") {
            _ = try? await runNotifySend(title: notification.title, body: notification.body)
            return
        }
#endif
        // No desktop bus — accept as no-op success (logged by callers if needed).
    }

    public func postBatch(identifier: String, title: String, body: String) async throws {
        try await post(
            ChapterNotification(identifier: identifier, title: title, body: body)
        )
    }

    public func removePending(identifiers: [String]) async {
        postedIdentifiers.subtract(identifiers)
    }

    public func removeDelivered(identifiers: [String]) async {
        postedIdentifiers.subtract(identifiers)
    }

    public func removeAll() async {
        postedIdentifiers.removeAll()
    }

#if os(Linux)
    private func isExecutableOnPath(_ name: String) -> Bool {
        let path = ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin:/bin"
        for dir in path.split(separator: ":") {
            let candidate = URL(fileURLWithPath: String(dir)).appendingPathComponent(name)
            if FileManager.default.isExecutableFile(atPath: candidate.path) {
                return true
            }
        }
        return false
    }

    private func runNotifySend(title: String, body: String) async throws -> Bool {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            process.arguments = ["notify-send", "--app-name=Aidoku", title, body]
            process.standardOutput = Pipe()
            process.standardError = Pipe()
            do {
                try process.run()
                process.terminationHandler = { proc in
                    continuation.resume(returning: proc.terminationStatus == 0)
                }
            } catch {
                continuation.resume(throwing: PlatformError.io(error.localizedDescription))
            }
        }
    }
#endif
}
