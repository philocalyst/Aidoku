//
//  TrackUpdate.swift
//  AidokuDomain
//

import Foundation

/// Partial tracking state to push to a tracker.
public struct TrackUpdate: Hashable, Codable, Sendable {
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

    public var isEmpty: Bool {
        score == nil
            && status == nil
            && lastReadChapter == nil
            && lastReadVolume == nil
            && startReadDate == nil
            && finishReadDate == nil
    }
}
