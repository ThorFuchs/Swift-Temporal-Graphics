import TemporalCore
import TemporalFoundation

public enum DayWeekProfile: String, CaseIterable, Sendable {
    case dayCard = "calendar.day-card"
    case dayFolio = "calendar.day-folio"
    case weekStrip = "calendar.week-strip"
    case weekGrid = "calendar.week-grid"
}
public enum WeekStripOrientation: String, Sendable { case horizontal, vertical }

/// An ISO week is always the canonical Monday–Sunday week. A display week is
/// a distinct seven-day window containing a supplied date, using presentation
/// firstWeekday. In particular a Sunday-first window is never relabelled ISO.
public enum DayWeekContext: Sendable {
    case day(CivilDate)
    case isoWeek(CivilDate)
    case displayWeek(containing: CivilDate)
}
public struct ProjectedCivilDay: Sendable {
    public let date: CivilDate
    public let labels: CivilDayLabels
    public let muted: Bool
}
public struct DayWeekProjection: Sendable {
    public let days: [ProjectedCivilDay]
    public let title: String
    public let isoWeek: CivilDate?
    public let isoWeekLabel: String?
    public let firstWeekday: Weekday

    public init(context: DayWeekContext,presentation: GregorianPresentation,
                mutedWeekdays: Set<Weekday> = []) throws {
        let bridge = presentation.bridge
        let start: CivilDate, count: Int, iso: CivilDate?
        switch context {
        case let .day(value):
            guard value.granule.kind == .day else { throw GraphicsError.invalidAnchor }
            start = value; count = 1; iso = nil
        case let .isoWeek(value):
            guard value.granule.kind == .week else { throw GraphicsError.invalidAnchor }
            start = try bridge.coverage(of:value).first; count = 7; iso = value
        case let .displayWeek(value):
            guard value.granule.kind == .day else { throw GraphicsError.invalidAnchor }
            let weekday = try bridge.weekday(of:value)
            let backward = (weekday.rawValue-presentation.firstWeekday.rawValue+7)%7
            start = try bridge.day(after:value,offset:-backward); count = 7; iso = nil
        }
        var values: [ProjectedCivilDay] = []
        for i in 0..<count {
            let day = i == 0 ? start : try bridge.day(after:start,offset:i)
            let weekday = try bridge.weekday(of:day)
            values.append(ProjectedCivilDay(date:day,labels:try bridge.dayLabels(day),
                                            muted:mutedWeekdays.contains(weekday)))
        }
        self.days = values; self.isoWeek = iso
        if let iso,case let .week(y,w) = iso.granule {
            self.isoWeekLabel = "\(y)-W\(w < 10 ? "0" : "")\(w)"
        } else { self.isoWeekLabel = nil }
        self.firstWeekday = try bridge.weekday(of:start)
        self.title = count == 1 ? values[0].labels.fullDate :
            try bridge.dayRangeTitle(first:values[0].date,last:values[count-1].date)
    }
}

/// Body text is pre-segmented, bounded, and never an hourly appointment.
public enum DayWeekMode: Sendable {
    case structure
    case highlight(days: Set<CivilDate>, ranges: [CivilDateRange])
    case annotation([CivilDate:[AnnotationMark]])
    case content([CivilDate:[String]])
}
