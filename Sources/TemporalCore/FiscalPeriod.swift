// Month-aligned fiscal periodization over Gregorian civil dates only.
public enum FiscalPeriodError: Error, Equatable, Sendable {
    case invalidStartMonth, unsupportedFiscalYear, invalidQuarter, invalidHalf, expectedDay
}

/// Naming is a presentation/admission convention, not a calendar identity.
public enum FiscalYearNaming: String, CaseIterable, Hashable, Sendable {
    case startYear, endYear
}

public struct FiscalCalendar: Hashable, Sendable {
    public let startMonth: Int
    public init(startMonth: Int) throws {
        guard (1...12).contains(startMonth) else { throw FiscalPeriodError.invalidStartMonth }
        self.startMonth = startMonth
    }

    public func year(containing date: CivilDate) throws -> FiscalYear {
        guard case let .day(y,m,_) = date.granule else { throw FiscalPeriodError.expectedDay }
        return try FiscalYear(calendar:self, startYear:m < startMonth ? y-1 : y)
    }

    public func period(containing date: CivilDate) throws -> FiscalQuarter {
        let year = try year(containing:date)
        guard case let .day(_,m,_) = date.granule else { throw FiscalPeriodError.expectedDay }
        let offset = (m-startMonth+12)%12
        return try FiscalQuarter(year:year, quarter:offset/3+1)
    }
}

/// Canonical identity uses the actual starting Gregorian year and calendar.
/// Require the complete twelve-month period to fit the core civil domain.
public struct FiscalYear: Hashable, Sendable {
    public let calendar: FiscalCalendar
    public let startYear: Int
    public var endYear: Int { calendar.startMonth == 1 ? startYear : startYear+1 }

    public init(calendar: FiscalCalendar,startYear: Int) throws {
        guard (1600...9999).contains(startYear),
              calendar.startMonth == 1 || startYear < 9999
        else { throw FiscalPeriodError.unsupportedFiscalYear }
        self.calendar = calendar; self.startYear = startYear
    }

    public init(calendar: FiscalCalendar,labelYear: Int,naming: FiscalYearNaming) throws {
        guard (1600...9999).contains(labelYear) else { throw FiscalPeriodError.unsupportedFiscalYear }
        try self.init(calendar:calendar,startYear:naming == .endYear && calendar.startMonth != 1 ? labelYear-1 : labelYear)
    }

    public func labelYear(_ naming: FiscalYearNaming) -> Int {
        naming == .startYear ? startYear : endYear
    }
}

public struct FiscalQuarter: Hashable, Sendable {
    public let year: FiscalYear
    public let quarter: Int
    public init(year: FiscalYear,quarter: Int) throws {
        guard (1...4).contains(quarter) else { throw FiscalPeriodError.invalidQuarter }
        self.year = year; self.quarter = quarter
    }
}

public struct FiscalHalfYear: Hashable, Sendable {
    public let year: FiscalYear
    public let half: Int
    public init(year: FiscalYear,half: Int) throws {
        guard (1...2).contains(half) else { throw FiscalPeriodError.invalidHalf }
        self.year = year; self.half = half
    }
}

/// Fiscal periods do not extend DateGranule or CalendarSystem.
public enum FiscalPeriod: Hashable, Sendable {
    case year(FiscalYear), quarter(FiscalQuarter), halfYear(FiscalHalfYear)

    public enum Kind: String, Hashable, Sendable { case year, quarter, halfYear }
    public var kind: Kind {
        switch self {
        case .year: .year
        case .quarter: .quarter
        case .halfYear: .halfYear
        }
    }
    public var fiscalYear: FiscalYear {
        switch self {
        case let .year(y): y
        case let .quarter(q): q.year
        case let .halfYear(h): h.year
        }
    }
    public var index: Int {
        switch self {
        case .year: 1
        case let .quarter(q): q.quarter
        case let .halfYear(h): h.half
        }
    }
    public var monthCount: Int {
        switch self {
        case .year: 12
        case .quarter: 3
        case .halfYear: 6
        }
    }
    public func months() throws -> [CivilDate] {
        let year = fiscalYear
        let first = year.startYear*12+year.calendar.startMonth-1+(index-1)*monthCount
        return try (first..<(first+monthCount)).map {
            try CivilDate(calendarSystem:.gregorianISO,granule:.month(year:$0/12,month:$0%12+1))
        }
    }
}
