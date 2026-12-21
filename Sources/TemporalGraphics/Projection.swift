import TemporalCore
import TemporalFoundation

public enum GraphicsError: Error, Equatable, Sendable {
    case invalidViewport, unsupportedMode, invalidAnchor, annotationOverflow, textDoesNotFit, invalidText
    /// Artwork is not JPEG/PNG, or a zone would crop away more than the admitted share (§9.3).
    case artworkDoesNotFit
}

public enum MonthProfile: String, Sendable {
    case grid = "calendar.month-grid"
    case folio = "calendar.month-folio"
}
public enum MonthCell: Hashable, Sendable {
    case padding
    case day(CivilDate)
}

/// Pure month projection: padding never acquires a temporal identity.
/// Layout and theme do not participate in this step.
public struct MonthProjection: Sendable {
    public let month: CivilDate
    public let cells: [MonthCell]
    public let weekdayLabels: [String]
    public let title: String
    public let mutedDates: Set<CivilDate>
    public var rows: Int { cells.count / 7 }

    public init(month: CivilDate, bridge: CalendarBridge, mutedWeekdays: Set<Weekday> = []) throws {
        let days = try bridge.days(in:month)
        guard let first = days.first else { throw GraphicsError.invalidAnchor }
        let offset = (try bridge.weekday(of:first).rawValue - bridge.displayFirstWeekday.rawValue + 7) % 7
        var cells = Array(repeating:MonthCell.padding,count:offset)
        cells += days.map(MonthCell.day)
        cells += Array(repeating:.padding,count:(7 - cells.count % 7) % 7)
        let labels = bridge.weekdayLabels()
        guard labels.count == 7 else { throw GraphicsError.invalidAnchor }
        self.month = month; self.cells = cells; self.weekdayLabels = labels
        self.title = try bridge.monthTitle(month)
        self.mutedDates = Set(try days.filter { mutedWeekdays.contains(try bridge.weekday(of:$0)) })
    }
}

/// Annotation order is the supplied array order. Initial marker vocabulary
/// is explicit and bounded; no implicit selection/content mixing.
public enum AnnotationMark: String, Sendable { case accent, warm, secondary }
public enum MonthContentMode: Sendable {
    case structure
    case highlight(days: Set<CivilDate>, ranges: [CivilDateRange])
    case annotation([CivilDate: [AnnotationMark]])
    case content([CivilDate: String])
}
