//
//  AppleNotificationService.swift
//  AidokuPlatform
//
//  UserNotifications backend for Apple platforms.
//

import Foundation

#if canImport(UserNotifications)
import UserNotifications

/// Local notifications via `UserNotifications`.
public actor AppleNotificationService: NotificationService {
    public static let categoryIdentifier = ChapterNotification.defaultCategory
    public static let threadIdentifier = ChapterNotification.defaultThread

    private let center: UNUserNotificationCenter

    public init(center: UNUserNotificationCenter = .current()) {
        self.center = center
    }

    public func requestAuthorization() async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .badge, .sound])) ?? false
        default:
            return false
        }
    }

    public func isAuthorized() async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        default:
            return false
        }
    }

    public func post(_ notification: ChapterNotification) async throws {
        guard await isAuthorized() else {
            throw PlatformError.authorizationDenied
        }

        let content = UNMutableNotificationContent()
        content.title = notification.title
        content.body = notification.body
        content.sound = .default
        content.threadIdentifier = notification.threadIdentifier
        content.categoryIdentifier = notification.categoryIdentifier

        var info: [AnyHashable: Any] = notification.userInfo
        if let sourceId = notification.sourceId {
            info[ChapterNotification.sourceIdKey] = sourceId
        }
        if let mangaId = notification.mangaId {
            info[ChapterNotification.mangaIdKey] = mangaId
        }
        content.userInfo = info

        let request = UNNotificationRequest(
            identifier: notification.identifier,
            content: content,
            trigger: nil
        )
        try await center.add(request)
    }

    public func postBatch(identifier: String, title: String, body: String) async throws {
        try await post(
            ChapterNotification(
                identifier: identifier,
                title: title,
                body: body
            )
        )
    }

    public func removePending(identifiers: [String]) async {
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    public func removeDelivered(identifiers: [String]) async {
        center.removeDeliveredNotifications(withIdentifiers: identifiers)
    }

    public func removeAll() async {
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }

    /// Register the default "new chapters" category (call once at launch).
    public func registerDefaultCategories() {
        let open = UNNotificationAction(
            identifier: "OPEN_MANGA",
            title: "Open",
            options: [.foreground]
        )
        let category = UNNotificationCategory(
            identifier: Self.categoryIdentifier,
            actions: [open],
            intentIdentifiers: [],
            options: []
        )
        center.setNotificationCategories([category])
    }
}

#else

/// Stub when UserNotifications is unavailable.
public actor AppleNotificationService: NotificationService {
    public init() {}

    public func requestAuthorization() async -> Bool { false }
    public func isAuthorized() async -> Bool { false }

    public func post(_ notification: ChapterNotification) async throws {
        throw PlatformError.unsupported("UserNotifications unavailable")
    }

    public func postBatch(identifier: String, title: String, body: String) async throws {
        throw PlatformError.unsupported("UserNotifications unavailable")
    }

    public func removePending(identifiers: [String]) async {}
    public func removeDelivered(identifiers: [String]) async {}
    public func removeAll() async {}
}

#endif
