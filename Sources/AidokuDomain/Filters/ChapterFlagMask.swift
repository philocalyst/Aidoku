//
//  ChapterFlagMask.swift
//  AidokuDomain
//
//  Chapter flags are stored in an Int16-compatible bit field:
//    ascending:     0b0000000000000001
//    sort:          0b0000000000001110
//    dwnld filter:  0b0000000000110000
//    unread filter: 0b0000000011000000
//    locked filter: 0b0000001100000000
//

/// Bit masks for packed chapter list sort/filter flags.
public enum ChapterFlagMask: Sendable {
    public static let sortAscending: Int = 1
    public static let sortMethod: Int = 0b1110
    public static let downloadFilterEnabled: Int = 1 << 4
    public static let downloadFilterExcluded: Int = 1 << 5
    public static let unreadFilterEnabled: Int = 1 << 6
    public static let unreadFilterExcluded: Int = 1 << 7
    public static let lockedFilterEnabled: Int = 1 << 8
    public static let lockedFilterExcluded: Int = 1 << 9
}
