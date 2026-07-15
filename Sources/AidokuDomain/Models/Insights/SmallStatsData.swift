//
//  SmallStatsData.swift
//  AidokuDomain
//

/// Compact stat card: total / this month / this year with pluralization keys.
public struct SmallStatData: Hashable, Codable, Sendable {
    public var total: Int
    public var thisMonth: Int
    public var thisYear: Int
    /// Localization key or plain label for plural form.
    public var subtitle: String
    /// Localization key or plain label for singular form.
    public var singularSubtitle: String?

    public init(
        total: Int = 0,
        thisMonth: Int = 0,
        thisYear: Int = 0,
        subtitle: String,
        singularSubtitle: String? = nil
    ) {
        self.total = total
        self.thisMonth = thisMonth
        self.thisYear = thisYear
        self.subtitle = subtitle
        self.singularSubtitle = singularSubtitle
    }

    public func label(for count: Int) -> String {
        if count == 1, let singularSubtitle {
            return singularSubtitle
        }
        return subtitle
    }
}
