//
//  NotificationService.swift
//  AidokuPlatform
//
//  Local chapter / library update notifications.
//

import Foundation

/// Payload for a local chapter notification.
public struct ChapterNotification: Sendable, Equatable, Identifiable {
    public var id: String { identifier }

    public let identifier: String
    public let title: String
    public let body: String
    public let sourceId: String?
    public let mangaId: String?
    public let userInfo: [String: String]
    public let threadIdentifier: String
    public let categoryIdentifier: String

    public init(
        identifier: String,
        title: String,
        body: String,
        sourceId: String? = nil,
        mangaId: String? = nil,
        userInfo: [String: String] = [:],
        threadIdentifier: String = ChapterNotification.defaultThread,
        categoryIdentifier: String = ChapterNotification.defaultCategory
    ) {
        self.identifier = identifier
        self.title = title
        self.body = body
        self.sourceId = sourceId
        self.mangaId = mangaId
        self.userInfo = userInfo
        self.threadIdentifier = threadIdentifier
        self.categoryIdentifier = categoryIdentifier
    }

    public static let defaultThread = "newChapters"
    public static let defaultCategory = "newChapters"
    public static let sourceIdKey = "sourceId"
    public static let mangaIdKey = "mangaId"

    /// Convenience builder matching legacy NotificationManager shape.
    public static func newChapters(
        sourceId: String,
        mangaId: String,
        mangaTitle: String,
        chapterCount: Int,
        timestamp: Int = Int(Date().timeIntervalSince1970)
    ) -> ChapterNotification {
        let body: String
        if chapterCount == 1 {
            body = "1 new chapter available"
        } else {
            body = "\(chapterCount) new chapters available"
        }
        return ChapterNotification(
            identifier: "newChapters.\(sourceId).\(mangaId).\(timestamp)",
            title: mangaTitle,
            body: body,
            sourceId: sourceId,
            mangaId: mangaId,
            userInfo: [
                sourceIdKey: sourceId,
                mangaIdKey: mangaId
            ]
        )
    }
}

/// Cross-platform local notification service.
public protocol NotificationService: Sendable {
    func requestAuthorization() async -> Bool
    func isAuthorized() async -> Bool
    func post(_ notification: ChapterNotification) async throws
    func postBatch(identifier: String, title: String, body: String) async throws
    func removePending(identifiers: [String]) async
    func removeDelivered(identifiers: [String]) async
    func removeAll() async
}

public extension NotificationService {
    func postBatch(title: String, body: String) async throws {
        let id = "newChapters.batch.\(Int(Date().timeIntervalSince1970))"
        try await postBatch(identifier: id, title: title, body: body)
    }
}
