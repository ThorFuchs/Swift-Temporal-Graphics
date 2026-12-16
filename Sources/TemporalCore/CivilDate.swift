// A civil granule is not a timestamp or a span.
public enum TemporalValueError: Error, Equatable, Sendable {
    case unsupportedYear, invalidCoordinate, incompatibleGranules, reversedRange
    case invalidInteger
}

/// Initial bounded civil profile: modern Gregorian dates, ISO week-year,
/// decade starts divisible by 10, century/millennium starts congruent to 1.
public enum CalendarSystem: String, Hashable, Sendable {
    case gregorianISO
}

public enum DateGranule: Hashable, Sendable {
    case day(year: Int, month: Int, day: Int)
    case week(weekYear: Int, week: Int)
    case month(year: Int, month: Int)
    case quarter(year: Int, quarter: Int)
    case year(Int)
    case decade(firstYear: Int)
    case century(firstYear: Int)
    case millennium(firstYear: Int)

    public enum Kind: Hashable, Sendable {
        case day, week, month, quarter, year, decade, century, millennium
    }
    public var kind: Kind {
        switch self {
        case .day: .day
        case .week: .week
        case .month: .month
        case .quarter: .quarter
        case .year: .year
        case .decade: .decade
        case .century: .century
        case .millennium: .millennium
        }
    }

    fileprivate var coordinates: [Int] {
        switch self {
        case let .day(y,m,d): [y,m,d]
        case let .week(y,w): [y,w]
        case let .month(y,m): [y,m]
        case let .quarter(y,q): [y,q]
        case let .year(y), let .decade(y), let .century(y), let .millennium(y): [y]
        }
    }
}

/// No Comparable conformance: a year and a contained month are not
/// members of the same ordered domain.
public struct CivilDate: Hashable, Sendable {
    public let calendarSystem: CalendarSystem
    public let granule: DateGranule

    public init(calendarSystem: CalendarSystem, granule: DateGranule) throws {
        let y = granule.coordinates[0]
        guard (1600...9999).contains(y) else { throw TemporalValueError.unsupportedYear }
        switch granule {
        case let .day(_,m,d):
            guard (1...12).contains(m), (1...Self.daysInMonth(year: y, month: m)).contains(d)
            else { throw TemporalValueError.invalidCoordinate }
        case let .week(_,w):
            guard (1...Self.weeksInISOYear(y)).contains(w) else { throw TemporalValueError.invalidCoordinate }
        case let .month(_,m):
            guard (1...12).contains(m) else { throw TemporalValueError.invalidCoordinate }
        case let .quarter(_,q):
            guard (1...4).contains(q) else { throw TemporalValueError.invalidCoordinate }
        case .decade:
            guard y % 10 == 0, y <= 9990 else { throw TemporalValueError.invalidCoordinate }
        case .century:
            guard (y - 1) % 100 == 0, y <= 9900 else { throw TemporalValueError.invalidCoordinate }
        case .millennium:
            guard (y - 1) % 1000 == 0, y <= 9000 else { throw TemporalValueError.invalidCoordinate }
        case .year: break
        }
        self.calendarSystem = calendarSystem
        self.granule = granule
    }

    public static func isLeapYear(_ year: Int) -> Bool {
        year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
    }
    private static func daysInMonth(year: Int, month: Int) -> Int {
        switch month {
        case 2: isLeapYear(year) ? 29 : 28
        case 4,6,9,11: 30
        default: 31
        }
    }
    private static func weeksInISOYear(_ year: Int) -> Int {
        let previous = year - 1
        let jan1 = (previous + previous / 4 - previous / 100 + previous / 400) % 7
        return jan1 == 3 || (jan1 == 2 && isLeapYear(year)) ? 53 : 52
    }
    public func precedes(_ other: CivilDate) throws -> Bool {
        guard calendarSystem == other.calendarSystem, granule.kind == other.granule.kind
        else { throw TemporalValueError.incompatibleGranules }
        return granule.coordinates.lexicographicallyPrecedes(other.granule.coordinates)
    }
}

/// Initial finite inclusive range, in one civil granule domain.
public struct CivilDateRange: Hashable, Sendable {
    public let first: CivilDate
    public let last: CivilDate
    public init(first: CivilDate, last: CivilDate) throws {
        guard !(try last.precedes(first)) else { throw TemporalValueError.reversedRange }
        self.first = first
        self.last = last
    }
    public func contains(_ value: CivilDate) throws -> Bool {
        let before = try value.precedes(first)
        let after = try last.precedes(value)
        return !before && !after
    }
}
