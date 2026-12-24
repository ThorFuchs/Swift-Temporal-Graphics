import Foundation
import TemporalCore

public enum CalendarBridgeError: Error, Equatable, Sendable {
    case expectedDay, expectedMonth, invalidWeekday, unsupportedDate, invalidZone
}

public enum Weekday: Int, CaseIterable, Sendable {
    case sunday = 1, monday, tuesday, wednesday, thursday, friday, saturday
}

/// Weekday label forms: full name, abbreviation, initial.
public enum WeekdaySymbolForm: String, CaseIterable, Sendable { case wide, short, narrow }

public struct CivilDayCoverage: Equatable, Sendable {
    public let first: CivilDate
    public let last: CivilDate
    public let dayCount: Int
}

/// Calendar arithmetic is explicitly UTC and uses ISO week rules. UTC here is
/// a structural computational carrier only, not a conversion to an Instant.
public struct CalendarBridge: Sendable {
    public let localeIdentifier: String
    public let displayFirstWeekday: Weekday
    public init(localeIdentifier: String, displayFirstWeekday: Weekday) {
        self.localeIdentifier = localeIdentifier
        self.displayFirstWeekday = displayFirstWeekday
    }
    private func calendar(zone: TimeZone) -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.locale = Locale(identifier: localeIdentifier)
        c.timeZone = zone
        c.firstWeekday = Weekday.monday.rawValue
        c.minimumDaysInFirstWeek = 4
        return c
    }
    private var structural: Calendar { calendar(zone: TimeZone(secondsFromGMT: 0)!) }

    private func dayCarrier(_ date: CivilDate, in c: Calendar) throws -> Foundation.Date {
        guard case let .day(y,m,d) = date.granule else { throw CalendarBridgeError.expectedDay }
        guard let carrier = c.date(from: DateComponents(year:y,month:m,day:d,hour:12))
        else { throw CalendarBridgeError.unsupportedDate }
        let check = c.dateComponents([.era,.year,.month,.day,.hour], from: carrier)
        guard check.era == 1, check.year == y, check.month == m, check.day == d, check.hour == 12
        else { throw CalendarBridgeError.unsupportedDate }
        return carrier
    }
    private func civilDay(_ carrier: Foundation.Date, in c: Calendar) throws -> CivilDate {
        let p = c.dateComponents([.era,.year,.month,.day], from: carrier)
        guard p.era == 1, let y = p.year, let m = p.month, let d = p.day
        else { throw CalendarBridgeError.unsupportedDate }
        return try CivilDate(calendarSystem: .gregorianISO, granule: .day(year:y,month:m,day:d))
    }
    public func day(after day: CivilDate, offset: Int = 1) throws -> CivilDate {
        // Bound host arithmetic before handing it to ICU.
        guard (-3_100_000...3_100_000).contains(offset) else { throw CalendarBridgeError.unsupportedDate }
        let c = structural
        let carrier = try dayCarrier(day, in:c)
        guard let shifted = c.date(byAdding:.day,value:offset,to:carrier)
        else { throw CalendarBridgeError.unsupportedDate }
        return try civilDay(shifted,in:c)
    }
    public func weekday(of day: CivilDate) throws -> Weekday {
        let c = structural
        guard let result = Weekday(rawValue:c.component(.weekday,from:try dayCarrier(day,in:c)))
        else { throw CalendarBridgeError.invalidWeekday }
        return result
    }
    public func days(in month: CivilDate) throws -> [CivilDate] {
        guard case let .month(y,m) = month.granule else { throw CalendarBridgeError.expectedMonth }
        let first = try CivilDate(calendarSystem:month.calendarSystem,granule:.day(year:y,month:m,day:1))
        let c = structural
        guard let range = c.range(of:.day,in:.month,for:try dayCarrier(first,in:c))
        else { throw CalendarBridgeError.unsupportedDate }
        return try range.map { try CivilDate(calendarSystem:month.calendarSystem,granule:.day(year:y,month:m,day:$0)) }
    }
    public func isoWeek(of day: CivilDate) throws -> CivilDate {
        let c = structural
        let p = c.dateComponents([.yearForWeekOfYear,.weekOfYear],from:try dayCarrier(day,in:c))
        guard let y = p.yearForWeekOfYear, let w = p.weekOfYear else { throw CalendarBridgeError.unsupportedDate }
        return try CivilDate(calendarSystem:day.calendarSystem,granule:.week(weekYear:y,week:w))
    }
    /// Explicit projection of a granule into inclusive civil-day coverage.
    /// No implicit coarse-Date-to-day or Date-to-Instant coercion.
    public func coverage(of value: CivilDate) throws -> CivilDayCoverage {
        let c = structural
        func day(_ y: Int,_ m: Int,_ d: Int) throws -> CivilDate {
            try CivilDate(calendarSystem:value.calendarSystem,granule:.day(year:y,month:m,day:d))
        }
        let first: CivilDate, last: CivilDate
        switch value.granule {
        case .day:
            first = value; last = value
        case let .week(y,w):
            guard let start = c.date(from:DateComponents(hour:12,weekday:2,weekOfYear:w,yearForWeekOfYear:y)),
                  c.component(.yearForWeekOfYear,from:start) == y,
                  c.component(.weekOfYear,from:start) == w,
                  c.component(.weekday,from:start) == 2,
                  let end = c.date(byAdding:.day,value:6,to:start)
            else { throw CalendarBridgeError.unsupportedDate }
            first = try civilDay(start,in:c); last = try civilDay(end,in:c)
        case let .month(y,m):
            first = try day(y,m,1)
            guard let end = try days(in:value).last else { throw CalendarBridgeError.unsupportedDate }
            last = end
        case let .quarter(y,q):
            first = try day(y,3*q-2,1)
            let endMonth = try CivilDate(calendarSystem:value.calendarSystem,granule:.month(year:y,month:3*q))
            guard let end = try days(in:endMonth).last else { throw CalendarBridgeError.unsupportedDate }
            last = end
        case let .year(y):
            first = try day(y,1,1); last = try day(y,12,31)
        case let .decade(y):
            first = try day(y,1,1); last = try day(y+9,12,31)
        case let .century(y):
            first = try day(y,1,1); last = try day(y+99,12,31)
        case let .millennium(y):
            first = try day(y,1,1); last = try day(y+999,12,31)
        }
        guard let distance = c.dateComponents([.day],from:try dayCarrier(first,in:c),to:try dayCarrier(last,in:c)).day,
              distance >= 0 else { throw CalendarBridgeError.unsupportedDate }
        return CivilDayCoverage(first:first,last:last,dayCount:distance+1)
    }
    public func monthTitle(_ month: CivilDate) throws -> String {
        guard let first = try days(in:month).first else { throw CalendarBridgeError.unsupportedDate }
        let c = structural
        let f = DateFormatter()
        f.locale = Locale(identifier:localeIdentifier); f.calendar = c; f.timeZone = c.timeZone
        f.setLocalizedDateFormatFromTemplate("MMMM yyyy")
        return f.string(from:try dayCarrier(first,in:c))
    }
    /// Locale-specific standalone month name, never a temporal identity.
    public func monthName(_ month: CivilDate) throws -> String {
        guard let first = try days(in:month).first else { throw CalendarBridgeError.unsupportedDate }
        let c = structural
        let f = DateFormatter()
        f.locale = Locale(identifier:localeIdentifier); f.calendar = c; f.timeZone = c.timeZone
        f.setLocalizedDateFormatFromTemplate("LLLL")
        return f.string(from:try dayCarrier(first,in:c))
    }
    public func weekdayLabels() -> [String] {
        let f = DateFormatter()
        f.locale = Locale(identifier:localeIdentifier); f.calendar = structural; f.timeZone = structural.timeZone
        let symbols: [String]? = f.shortStandaloneWeekdaySymbols
        guard let symbols, symbols.count == 7 else { return [] }
        let start = displayFirstWeekday.rawValue - 1
        return (0..<7).map { symbols[(start + $0) % 7] }
    }

    /// Standalone weekday names in display order. `wide` is the full name,
    /// `short` the abbreviated and `narrow` the initial form. Initials can be
    /// ambiguous; callers keep the wide name as the accessible name.
    public func weekdaySymbols(form: WeekdaySymbolForm) -> [String] {
        let f = DateFormatter()
        f.locale = Locale(identifier:localeIdentifier); f.calendar = structural; f.timeZone = structural.timeZone
        let symbols: [String]?
        switch form {
        case .wide: symbols = f.standaloneWeekdaySymbols
        case .short: symbols = f.shortStandaloneWeekdaySymbols
        case .narrow: symbols = f.veryShortStandaloneWeekdaySymbols
        }
        guard let symbols, symbols.count == 7 else { return [] }
        let start = displayFirstWeekday.rawValue - 1
        return (0..<7).map { symbols[(start + $0) % 7] }
    }
    /// Locale-specific standalone month name, full or CLDR-abbreviated.
    public func monthName(_ month: CivilDate,abbreviated: Bool) throws -> String {
        guard !abbreviated else {
            guard let first = try days(in:month).first else { throw CalendarBridgeError.unsupportedDate }
            let c = structural
            let f = DateFormatter()
            f.locale = Locale(identifier:localeIdentifier); f.calendar = c; f.timeZone = c.timeZone
            f.setLocalizedDateFormatFromTemplate("LLL")
            return f.string(from:try dayCarrier(first,in:c))
        }
        return try monthName(month)
    }

    /// Host civil-day bounds in a named time zone. This is intentionally a
    /// Foundation DateInterval, NOT an exact TT interval. No skipped-day
    /// normalization. A day without an admitted noon is conservatively refused.
    public func hostDayBounds(_ day: CivilDate, zoneIdentifier: String) throws -> DateInterval {
        guard let zone = TimeZone(identifier:zoneIdentifier) else { throw CalendarBridgeError.invalidZone }
        let c = calendar(zone:zone)
        let carrier = try dayCarrier(day,in:c)
        guard let bounds = c.dateInterval(of:.day,for:carrier),
              try civilDay(bounds.start,in:c) == day
        else { throw CalendarBridgeError.unsupportedDate }
        return bounds
    }
}


extension CalendarBridge {
    /// Structural UTC carrier, Gregorian calendar, caller-supplied locale.
    /// No system-current calendar, locale or time zone participates.
    public func dayLabels(_ day: CivilDate) throws -> CivilDayLabels {
        let c = structural
        let date = try dayCarrier(day,in:c)
        let f = DateFormatter()
        f.locale = Locale(identifier:localeIdentifier); f.calendar = c; f.timeZone = c.timeZone
        func format(_ skeleton: String) -> String {
            f.setLocalizedDateFormatFromTemplate(skeleton)
            return f.string(from:date)
        }
        return CivilDayLabels(number:format("d"),weekdayShort:format("EEE"),
                              weekdayLong:format("EEEE"),monthShort:format("LLL"),
                              monthYear:format("MMMM yyyy"),fullDate:format("EEEE d MMMM yyyy"))
    }

    /// Day and month without the year, such as `14 Dec`.
    public func dayMonthLabel(_ day: CivilDate) throws -> String {
        try formatted(day,skeleton:"dMMM")
    }
    /// The abbreviated name of a calendar quarter, such as `Q4` or `T4`.
    public func quarterLabel(_ quarter: CivilDate) throws -> String {
        guard case .quarter = quarter.granule else { throw CalendarBridgeError.unsupportedDate }
        return try formatted(coverage(of:quarter).first,skeleton:"QQQ")
    }
    private func formatted(_ day: CivilDate,skeleton: String) throws -> String {
        let c = structural
        let f = DateFormatter()
        f.locale = Locale(identifier:localeIdentifier); f.calendar = c; f.timeZone = c.timeZone
        f.setLocalizedDateFormatFromTemplate(skeleton)
        return f.string(from:try dayCarrier(day,in:c))
    }

    /// The two inclusive civil days are formatted, not interpreted as an
    /// elapsed duration. DateIntervalFormatter supplies locale-specific grammar.
    public func dayRangeTitle(first: CivilDate,last: CivilDate) throws -> String {
        try dayRangeTitle(first:first,last:last,template:"yMMMd")
    }

    /// The same range in a chosen CLDR skeleton: `yMMMMd` (full month name),
    /// `yMMMd` (abbreviated) or `yMd` (numeric), for the title stages of a week sheet.
    public func dayRangeTitle(first: CivilDate,last: CivilDate,template: String) throws -> String {
        guard !(try last.precedes(first)) else { throw TemporalValueError.reversedRange }
        guard ["yMMMMd","yMMMd","yMd"].contains(template) else { throw CalendarBridgeError.unsupportedDate }
        let c = structural
        let f = DateIntervalFormatter()
        f.locale = Locale(identifier:localeIdentifier); f.calendar = c; f.timeZone = c.timeZone
        f.dateTemplate = template
        return f.string(from:try dayCarrier(first,in:c),to:try dayCarrier(last,in:c))
    }

    /// Optional locale weekend query, separate from displayFirstWeekday and
    /// ISO-week attribution. A caller chooses whether it affects styling.
    public func isLocaleWeekend(_ day: CivilDate) throws -> Bool {
        let c = structural
        return c.isDateInWeekend(try dayCarrier(day,in:c))
    }
}
