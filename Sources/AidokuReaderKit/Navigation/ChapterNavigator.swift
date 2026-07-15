//
//  ChapterNavigator.swift
//  AidokuReaderKit
//
//  Pure next/previous chapter selection with duplicate-chapter handling
//  (ported from ReaderViewController).
//

import AidokuDomain
import Foundation

/// Policy for walking the chapter list.
public struct ChapterNavigationPolicy: Sendable, Hashable, Codable {
    public var skipDuplicates: Bool
    public var markDuplicates: Bool

    public init(skipDuplicates: Bool = true, markDuplicates: Bool = true) {
        self.skipDuplicates = skipDuplicates
        self.markDuplicates = markDuplicates
    }

    public init(configuration: ReaderConfiguration) {
        self.skipDuplicates = configuration.skipDuplicateChapters
        self.markDuplicates = configuration.markDuplicateChapters
    }

    public static let `default` = ChapterNavigationPolicy()
}

/// Result of a chapter adjacency query.
public struct ChapterNavigationResult: Sendable, Hashable {
    public var chapter: ChapterDTO?
    /// Duplicates that should be marked read when leaving the current chapter.
    public var chaptersToMark: [ChapterDTO]

    public init(chapter: ChapterDTO?, chaptersToMark: [ChapterDTO] = []) {
        self.chapter = chapter
        self.chaptersToMark = chaptersToMark
    }
}

/// Pure chapter-list walker. Aidoku chapter lists are typically newest-first,
/// so "next" (reading forward) is a lower index and "previous" is a higher index.
public enum ChapterNavigator: Sendable {
    public static func areDuplicates(_ a: ChapterDTO, _ b: ChapterDTO) -> Bool {
        a.chapterNumber == b.chapterNumber
            && a.volumeNumber == b.volumeNumber
            && (!(a.chapterNumber == nil && a.volumeNumber == nil) || a.title == b.title)
    }

    public static func isValidScanlatorMatch(candidate: ChapterDTO, current: Set<String>) -> Bool {
        // ChapterDTO stores a single scanlator string; treat nil/empty as empty set.
        let nextSet: Set<String> = {
            if let s = candidate.scanlator, !s.isEmpty { return [s] }
            return []
        }()
        return current.isEmpty ? nextSet.isEmpty : !current.isDisjoint(with: nextSet)
    }

    /// - Parameters:
    ///   - chapterList: Newest-first list (Aidoku convention).
    ///   - current: Chapter currently open.
    ///   - isReadable: Host-provided lock/download check.
    public static func nextChapter(
        in chapterList: [ChapterDTO],
        current: ChapterDTO,
        policy: ChapterNavigationPolicy = .default,
        isReadable: (ChapterDTO) -> Bool = { !$0.locked }
    ) -> ChapterNavigationResult {
        guard var index = chapterList.firstIndex(of: current) else {
            return ChapterNavigationResult(chapter: nil)
        }

        var chaptersToMark: [ChapterDTO] = []
        var nextChapterInList: ChapterDTO?
        index -= 1

        while index >= 0 {
            let candidate = chapterList[index]
            if isReadable(candidate) {
                let isDuplicate = areDuplicates(candidate, current)
                if nextChapterInList == nil {
                    nextChapterInList = candidate
                }
                if policy.markDuplicates && isDuplicate {
                    chaptersToMark.append(candidate)
                }
                if !isDuplicate {
                    if policy.skipDuplicates {
                        let best = findBestMatch(
                            in: chapterList,
                            from: index,
                            step: -1,
                            firstCandidate: candidate,
                            current: current,
                            isReadable: isReadable
                        )
                        return ChapterNavigationResult(chapter: best, chaptersToMark: chaptersToMark)
                    }
                    return ChapterNavigationResult(chapter: nextChapterInList, chaptersToMark: chaptersToMark)
                } else if !policy.skipDuplicates && !policy.markDuplicates {
                    return ChapterNavigationResult(chapter: candidate, chaptersToMark: chaptersToMark)
                }
            }
            index -= 1
        }
        return ChapterNavigationResult(chapter: nil, chaptersToMark: chaptersToMark)
    }

    public static func previousChapter(
        in chapterList: [ChapterDTO],
        current: ChapterDTO,
        policy: ChapterNavigationPolicy = .default,
        isReadable: (ChapterDTO) -> Bool = { !$0.locked }
    ) -> ChapterNavigationResult {
        guard var index = chapterList.firstIndex(of: current) else {
            return ChapterNavigationResult(chapter: nil)
        }

        var chaptersToMark: [ChapterDTO] = []
        index += 1

        while index < chapterList.count {
            let candidate = chapterList[index]
            if isReadable(candidate) {
                let isDuplicate = areDuplicates(candidate, current)
                if !isDuplicate {
                    let best = findBestMatch(
                        in: chapterList,
                        from: index,
                        step: 1,
                        firstCandidate: candidate,
                        current: current,
                        isReadable: isReadable
                    )
                    return ChapterNavigationResult(chapter: best, chaptersToMark: chaptersToMark)
                }
                if policy.markDuplicates {
                    chaptersToMark.append(candidate)
                }
            }
            index += 1
        }
        return ChapterNavigationResult(chapter: nil, chaptersToMark: chaptersToMark)
    }

    private static func findBestMatch(
        in chapterList: [ChapterDTO],
        from index: Int,
        step: Int,
        firstCandidate: ChapterDTO,
        current: ChapterDTO,
        isReadable: (ChapterDTO) -> Bool
    ) -> ChapterDTO {
        let currentScanlators: Set<String> = {
            if let s = current.scanlator, !s.isEmpty { return [s] }
            return []
        }()

        var i = index
        while i >= 0 && i < chapterList.count {
            let next = chapterList[i]
            guard areDuplicates(next, firstCandidate) else { break }
            if isReadable(next) && isValidScanlatorMatch(candidate: next, current: currentScanlators) {
                return next
            }
            i += step
        }
        return firstCandidate
    }
}
