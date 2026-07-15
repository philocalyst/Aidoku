//
//  ReaderToolbarModel.swift
//  AidokuReaderKit
//
//  Pure chrome / toolbar state for reader UI (slider, page labels, titles).
//

import AidokuDomain
import Foundation

/// Direction of the page-progress slider.
public enum ReaderSliderDirection: String, Sendable, Hashable, Codable {
    case forward
    case backward

    public init(direction: ReadingDirection) {
        switch direction {
        case .rightToLeft: self = .backward
        case .leftToRight, .vertical: self = .forward
        }
    }
}

/// Immutable chrome model derived from session snapshot + configuration.
public struct ReaderToolbarModel: Sendable, Hashable, Codable, Equatable {
    public var currentPage: Int
    public var totalPages: Int
    public var sliderDirection: ReaderSliderDirection
    public var barsHidden: Bool
    public var chapterTitle: String
    public var volumeLabel: String?
    public var mangaTitle: String?
    public var isIncognito: Bool
    public var pagesLeft: Int
    /// 0…1 slider value (direction-aware).
    public var sliderValue: Double

    public init(
        currentPage: Int = 1,
        totalPages: Int = 0,
        sliderDirection: ReaderSliderDirection = .forward,
        barsHidden: Bool = false,
        chapterTitle: String = "",
        volumeLabel: String? = nil,
        mangaTitle: String? = nil,
        isIncognito: Bool = false
    ) {
        self.currentPage = currentPage
        self.totalPages = totalPages
        self.sliderDirection = sliderDirection
        self.barsHidden = barsHidden
        self.chapterTitle = chapterTitle
        self.volumeLabel = volumeLabel
        self.mangaTitle = mangaTitle
        self.isIncognito = isIncognito
        self.pagesLeft = max(0, totalPages - currentPage)
        self.sliderValue = Self.computeSliderValue(
            page: currentPage,
            total: totalPages,
            direction: sliderDirection
        )
    }

    public var pageLabel: String {
        guard totalPages > 0 else { return "—" }
        return "\(currentPage) / \(totalPages)"
    }

    public var pagesLeftLabel: String {
        guard totalPages > 0 else { return "" }
        if pagesLeft == 0 { return "Done" }
        return "\(pagesLeft) left"
    }

    public static func computeSliderValue(
        page: Int,
        total: Int,
        direction: ReaderSliderDirection
    ) -> Double {
        guard total > 1 else { return 0 }
        let t = Double(page - 1) / Double(total - 1)
        switch direction {
        case .forward: return min(max(t, 0), 1)
        case .backward: return min(max(1 - t, 0), 1)
        }
    }

    /// Convert a 0…1 slider value back to a page index.
    public static func page(
        forSliderValue value: Double,
        total: Int,
        direction: ReaderSliderDirection
    ) -> Int {
        guard total > 0 else { return 1 }
        let clamped = min(max(value, 0), 1)
        let t: Double = switch direction {
        case .forward: clamped
        case .backward: 1 - clamped
        }
        if total == 1 { return 1 }
        return min(max(Int(round(t * Double(total - 1))) + 1, 1), total)
    }

    public static func make(
        snapshot: ReaderSessionSnapshot,
        mangaTitle: String? = nil,
        isIncognito: Bool = false
    ) -> ReaderToolbarModel {
        let chapter = snapshot.chapter
        let volume: String? = {
            if chapter.chapterNumber != nil, let volumeNum = chapter.volumeNumber {
                return String(format: "Vol. %g", volumeNum)
            }
            return nil
        }()
        let title: String = {
            if let chapterNum = chapter.chapterNumber {
                return String(format: "Ch. %g", chapterNum)
            }
            if let volumeNum = chapter.volumeNumber {
                return String(format: "Vol. %g", volumeNum)
            }
            return chapter.title ?? ""
        }()

        return ReaderToolbarModel(
            currentPage: snapshot.currentPage,
            totalPages: snapshot.totalPages,
            sliderDirection: ReaderSliderDirection(direction: snapshot.configuration.direction),
            barsHidden: snapshot.barsHidden,
            chapterTitle: title,
            volumeLabel: volume,
            mangaTitle: mangaTitle,
            isIncognito: isIncognito
        )
    }

    public func updating(currentPage: Int, totalPages: Int? = nil) -> ReaderToolbarModel {
        var copy = self
        copy.currentPage = currentPage
        if let totalPages {
            copy.totalPages = totalPages
        }
        copy.pagesLeft = max(0, copy.totalPages - copy.currentPage)
        copy.sliderValue = Self.computeSliderValue(
            page: copy.currentPage,
            total: copy.totalPages,
            direction: copy.sliderDirection
        )
        return copy
    }
}
