import Foundation
import TemporalCore

public enum AstronomicalDayPolicy: Hashable, Sendable {
    /// Keep the source calendar label without any scale or zone conversion.
    case sourceReportedDate
    /// Interpret a UTC-labelled reported minute as a nominal UTC wall minute.
    case utcReportedMinute(zoneIdentifier: String)
    /// Explicit non-precision-critical approximation ONLY for unspecified UT.
    case approximateUTAsUTC(zoneIdentifier: String)
}

public struct AstronomicalDayProjection: Hashable, Sendable {
    public let date: CivilDate
    public let policy: AstronomicalDayPolicy
    public let original: AstronomicalTimestamp
}

/// No conversion into the exact J2000 TT instant domain. A result is the day
/// containing the displayed minute, not a proof of the true event's civil day.
public enum AstronomicalCalendarBridge {
    public static func project(_ timestamp: AstronomicalTimestamp,
                               policy: AstronomicalDayPolicy) throws -> AstronomicalDayProjection {
        let zoneIdentifier: String
        switch policy {
        case .sourceReportedDate:
            return AstronomicalDayProjection(date:timestamp.date,policy:policy,original:timestamp)
        case let .utcReportedMinute(zone):
            guard timestamp.scale == .utc else { throw AstronomicalError.unsupportedScale }
            zoneIdentifier = zone
        case let .approximateUTAsUTC(zone):
            guard timestamp.scale == .universalTimeUnspecified else { throw AstronomicalError.unsupportedScale }
            zoneIdentifier = zone
        }
        guard let zone = TimeZone(identifier:zoneIdentifier), let utc = TimeZone(secondsFromGMT:0)
        else { throw AstronomicalError.invalidZone }
        guard case let .day(y,m,d) = timestamp.date.granule, let minute = timestamp.time.minute
        else { throw AstronomicalError.expectedMinute }
        var c = Calendar(identifier:.gregorian)
        c.locale = Locale(identifier:"en_US_POSIX"); c.timeZone = utc
        guard let carrier = c.date(from:DateComponents(year:y,month:m,day:d,hour:timestamp.time.hour,minute:minute,second:0))
        else { throw AstronomicalError.invalidResponse }
        let check = c.dateComponents([.era,.year,.month,.day,.hour,.minute],from:carrier)
        guard check.era == 1,check.year == y,check.month == m,check.day == d,
              check.hour == timestamp.time.hour,check.minute == minute else { throw AstronomicalError.invalidResponse }
        c.timeZone = zone
        let p = c.dateComponents([.era,.year,.month,.day],from:carrier)
        guard p.era == 1,let yy=p.year,let mm=p.month,let dd=p.day else { throw AstronomicalError.invalidResponse }
        let day = try CivilDate(calendarSystem:.gregorianISO,granule:.day(year:yy,month:mm,day:dd))
        return AstronomicalDayProjection(date:day,policy:policy,original:timestamp)
    }
}
