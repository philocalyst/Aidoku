//
//  TrackUpdate.swift
//  AidokuTracking
//

import Foundation

/// Partial tracking state update to send to a tracker.
public struct TrackUpdate: Sendable, Hashable, Codable, Equatable {
    public var score: Int?
    public var status: TrackStatus?
    public var lastReadChapter: Float?
    public var lastReadVolume: Int?
    public var startReadDate: Date?
    public var finishReadDate: Date?

    public init(
        score: Int? = nil,
        status: TrackStatus? = nil,
        lastReadChapter: Float? = nil,
        lastReadVolume: Int? = nil,
        startReadDate: Date? = nil,
        finishReadDate: Date? = nil
    ) {
        self.score = score
        self.status = status
        self.lastReadChapter = lastReadChapter
        self.lastReadVolume = lastReadVolume
        self.startReadDate = startReadDate
        self.finishReadDate = finishReadDate
    }
}
