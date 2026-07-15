//
//  TrackState.swift
//  AidokuTracking
//

import Foundation

/// Current tracking state for a linked title.
public struct TrackState: Sendable, Hashable, Codable, Equatable {
    public var score: Int?
    public var status: TrackStatus?
    public var lastReadChapter: Float?
    public var lastReadVolume: Int?
    public var totalChapters: Int?
    public var totalVolumes: Int?
    public var startReadDate: Date?
    public var finishReadDate: Date?

    public init(
        score: Int? = nil,
        status: TrackStatus? = nil,
        lastReadChapter: Float? = nil,
        lastReadVolume: Int? = nil,
        totalChapters: Int? = nil,
        totalVolumes: Int? = nil,
        startReadDate: Date? = nil,
        finishReadDate: Date? = nil
    ) {
        self.score = score
        self.status = status
        self.lastReadChapter = lastReadChapter
        self.lastReadVolume = lastReadVolume
        self.totalChapters = totalChapters
        self.totalVolumes = totalVolumes
        self.startReadDate = startReadDate
        self.finishReadDate = finishReadDate
    }
}
