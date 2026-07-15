//
//  YearlyMonthData.swift
//  AidokuDomain
//

public enum Month: Int, CaseIterable, Codable, Sendable, Hashable {
    case january = 1
    case february
    case march
    case april
    case may
    case june
    case july
    case august
    case september
    case october
    case november
    case december
}

public struct MonthData: Hashable, Codable, Sendable {
    public var january: Int
    public var february: Int
    public var march: Int
    public var april: Int
    public var may: Int
    public var june: Int
    public var july: Int
    public var august: Int
    public var september: Int
    public var october: Int
    public var november: Int
    public var december: Int

    public init(
        january: Int = 0,
        february: Int = 0,
        march: Int = 0,
        april: Int = 0,
        may: Int = 0,
        june: Int = 0,
        july: Int = 0,
        august: Int = 0,
        september: Int = 0,
        october: Int = 0,
        november: Int = 0,
        december: Int = 0
    ) {
        self.january = january
        self.february = february
        self.march = march
        self.april = april
        self.may = may
        self.june = june
        self.july = july
        self.august = august
        self.september = september
        self.october = october
        self.november = november
        self.december = december
    }

    public func value(for month: Month) -> Int {
        switch month {
        case .january: january
        case .february: february
        case .march: march
        case .april: april
        case .may: may
        case .june: june
        case .july: july
        case .august: august
        case .september: september
        case .october: october
        case .november: november
        case .december: december
        }
    }

    public mutating func setValue(_ value: Int, for month: Month) {
        switch month {
        case .january: january = value
        case .february: february = value
        case .march: march = value
        case .april: april = value
        case .may: may = value
        case .june: june = value
        case .july: july = value
        case .august: august = value
        case .september: september = value
        case .october: october = value
        case .november: november = value
        case .december: december = value
        }
    }

    public mutating func add(_ amount: Int, to month: Month) {
        setValue(value(for: month) + amount, for: month)
    }

    public var maxValue: Int {
        [
            january, february, march, april, may, june,
            july, august, september, october, november, december,
        ].max() ?? 0
    }

    public var total: Int {
        [
            january, february, march, april, may, june,
            july, august, september, october, november, december,
        ].reduce(0, +)
    }

    public var asArray: [Int] {
        [
            january, february, march, april, may, june,
            july, august, september, october, november, december,
        ]
    }
}

public struct YearlyMonthData: Hashable, Codable, Sendable, Identifiable {
    public var id: Int { year }
    public var year: Int
    public var data: MonthData

    public init(year: Int, data: MonthData = MonthData()) {
        self.year = year
        self.data = data
    }
}
