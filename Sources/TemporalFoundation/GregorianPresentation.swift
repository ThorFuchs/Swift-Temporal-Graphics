import Foundation
import TemporalCore

/// First explicitly reviewed locale candidates. Adding an identifier requires
/// typography, calendar and localized-label qualification; no silent fallback.
public enum GregorianPresentationLocale: String, CaseIterable, Sendable {
    case enUS = "en_US", enGB = "en_GB", deDE = "de_DE", frFR = "fr_FR"
}

/// Locale controls presentation, never the canonical Gregorian/ISO calendar.
/// The display week start is a separate, explicitly overridable value.
public struct GregorianPresentation: Sendable {
    public let locale: GregorianPresentationLocale
    public let firstWeekday: Weekday
    public init(locale: GregorianPresentationLocale, firstWeekday: Weekday? = nil) throws {
        var c = Calendar(identifier:.gregorian)
        c.locale = Locale(identifier:locale.rawValue)
        c.timeZone = TimeZone(secondsFromGMT:0)!
        guard let resolved = firstWeekday ?? Weekday(rawValue:c.firstWeekday)
        else { throw CalendarBridgeError.invalidWeekday }
        self.locale = locale; self.firstWeekday = resolved
    }
    public var bridge: CalendarBridge {
        CalendarBridge(localeIdentifier:locale.rawValue,displayFirstWeekday:firstWeekday)
    }
}

/// Display strings are independent of CivilDate identity.
public struct CivilDayLabels: Equatable, Sendable {
    public let number: String
    public let weekdayShort: String
    public let weekdayLong: String
    public let monthShort: String
    public let monthYear: String
    public let fullDate: String
}
