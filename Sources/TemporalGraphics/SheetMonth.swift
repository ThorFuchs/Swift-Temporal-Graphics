import TemporalCore
import TemporalFoundation

/// Calendar semantics of one month sheet (§8): cells, week numbers by the
/// Thursday rule, weekday label forms with accessible names, titles.
/// Layout and theme do not participate in this step.
public struct SheetMonth: Sendable {
    public let projection: MonthProjection
    /// One ISO week per drawn row: the week of the row's Thursday, for any
    /// display week start. A week is a property of the row, not of its slots.
    public let weekNumbers: [CivilDate]
    public let weekdayLabels: [WeekdaySymbolForm: [String]]
    /// Full weekday names, the accessible names of every label form.
    public let weekdayNames: [String]
    public let weekdays: [Weekday]
    public let monthName: String
    public let monthAbbreviation: String
    public let year: String
    public let weekNumberHeading: String
    let weekAccessibleFormat: String
    /// Month number 1–12, for the artwork slot and its placeholder colour.
    public let monthNumber: Int
    /// Accessible name of the month artwork slot, e.g. "Monatsgrafik".
    public let artworkName: String
    /// Visible word on a placeholder, e.g. "Platzhalter".
    public let placeholderWord: String

    public var rows: Int { projection.rows }

    public init(month: CivilDate,bridge: CalendarBridge) throws {
        guard case let .month(y,mo) = month.granule else { throw GraphicsError.invalidAnchor }
        let projection = try MonthProjection(month:month,bridge:bridge)
        var labels: [WeekdaySymbolForm: [String]] = [:]
        for form in WeekdaySymbolForm.allCases {
            let values = bridge.weekdaySymbols(form:form)
            guard values.count == 7, values.allSatisfy({ !$0.isEmpty }) else { throw GraphicsError.invalidText }
            labels[form] = form == .wide ? values : values.map { $0.uppercased() }
        }
        let language = String(bridge.localeIdentifier.prefix(2))
        guard let words = Self.weekWords[language] else { throw GraphicsError.unsupportedMode }
        // Thursday rule: the row carries the ISO week of its Thursday.
        let days = try bridge.days(in:month)
        guard !days.isEmpty else { throw GraphicsError.invalidAnchor }
        let offset = (try bridge.weekday(of:days[0]).rawValue - bridge.displayFirstWeekday.rawValue + 7) % 7
        let thursday = (Weekday.thursday.rawValue - bridge.displayFirstWeekday.rawValue + 7) % 7
        var weeks: [CivilDate] = []
        for row in 0..<projection.rows {
            let day = try bridge.day(after:days[0],offset:row*7+thursday-offset)
            weeks.append(try bridge.isoWeek(of:day))
        }
        self.projection = projection
        weekNumbers = weeks
        weekdayLabels = labels
        weekdayNames = labels[.wide]!
        weekdays = (0..<7).map { Weekday(rawValue:(bridge.displayFirstWeekday.rawValue-1+$0)%7+1)! }
        monthName = try bridge.monthName(month,abbreviated:false)
        monthAbbreviation = try bridge.monthName(month,abbreviated:true)
        year = String(y)
        weekNumberHeading = words.heading
        weekAccessibleFormat = words.accessible
        monthNumber = mo
        (artworkName,placeholderWord) = Self.artworkWords[language] ?? ("Month artwork","Placeholder")
    }

    /// Displayed week number of a row (number only; the week year is in the
    /// accessible name, e.g. week 53 of 2020 in January 2021).
    public func weekNumber(row: Int) -> Int {
        guard case let .week(_,w) = weekNumbers[row].granule else { return 0 }
        return w
    }
    public func weekAccessibleName(row: Int) -> String {
        guard case let .week(y,w) = weekNumbers[row].granule else { return "" }
        return weekAccessibleFormat.replacingOccurrences(of:"{w}",with:String(w))
            .replacingOccurrences(of:"{y}",with:String(y))
    }
    static let artworkWords: [String: (String,String)] = [
        "de": ("Monatsgrafik","Platzhalter"),
        "en": ("Month artwork","Placeholder"),
        "fr": ("Illustration du mois","Espace réservé"),
        "pl": ("Grafika miesiąca","Symbol zastępczy"),
    ]
    static let weekWords: [String: (heading: String, accessible: String)] = [
        "de": ("KW","Kalenderwoche {w} des Jahres {y}"),
        "en": ("Wk","Week {w} of {y}"),
        "fr": ("Sem.","Semaine {w} de {y}"),
        "pl": ("Tydz.","Tydzień {w} roku {y}"),
    ]
}
