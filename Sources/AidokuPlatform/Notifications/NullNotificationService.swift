//
//  NullNotificationService.swift
//  AidokuPlatform
//

import Foundation

/// In-memory notification sink for tests / headless builds.
public actor NullNotificationService: NotificationService {
    public private(set) var posted: [ChapterNotification] = []
    public private(set) var authorizationGranted: Bool
    public var autoGrantAuthorization: Bool

    public init(authorizationGranted: Bool = true, autoGrantAuthorization: Bool = true) {
        self.authorizationGranted = authorizationGranted
        self.autoGrantAuthorization = autoGrantAuthorization
    }

    public func requestAuthorization() async -> Bool {
        if autoGrantAuthorization {
            authorizationGranted = true
        }
        return authorizationGranted
    }

    public func isAuthorized() async -> Bool {
        authorizationGranted
    }

    public func post(_ notification: ChapterNotification) async throws {
        guard authorizationGranted else { throw PlatformError.authorizationDenied }
        posted.append(notification)
    }

    public func postBatch(identifier: String, title: String, body: String) async throws {
        try await post(
            ChapterNotification(identifier: identifier, title: title, body: body)
        )
    }

    public func removePending(identifiers: [String]) async {
        posted.removeAll { identifiers.contains($0.identifier) }
    }

    public func removeDelivered(identifiers: [String]) async {
        await removePending(identifiers: identifiers)
    }

    public func removeAll() async {
        posted.removeAll()
    }

    public func setAuthorized(_ value: Bool) {
        authorizationGranted = value
    }
}
