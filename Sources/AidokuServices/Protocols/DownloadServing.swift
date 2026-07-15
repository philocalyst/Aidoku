//
//  DownloadServing.swift
//  AidokuServices
//

import AidokuDomain
import Foundation

/// Offline chapter download queue.
public protocol DownloadServing: Sendable {
    func queue(chapters: [ChapterID]) async throws
    func cancel(chapters: [ChapterID]) async throws
    func pause() async throws
    func resume() async throws
    func state(for chapter: ChapterID) async throws -> DownloadState
    func downloads() async throws -> [DownloadDescriptor]
    func removeDownload(for chapter: ChapterID) async throws
}
