import TemporalCore
import TemporalFoundation

/// Calendar semantics of a day or week sheet (TG11, draft E2 §5.3): the days
/// with their labels, the week title in three forms, the ISO week by the
/// Thursday rule and the month whose artwork the sheet shows. Layout and theme
/// do not participate in this step.
public struct SheetDayWeek: Sendable {
    public struct Day: Sendable {
        public let date: CivilDate
        public let number: Int
        public let weekday: Weekday
        /// Weekday names: wide as written („Montag“), short and narrow in capitals („MO.“, „M“).
        public let wide, short, narrow: String
        public let monthName, monthAbbreviation, year: String

        public func weekdayLabel(_ form: WeekdaySymbolForm) -> String {
            switch form { case .wide: wide; case .short: short; case .narrow: narrow }
        }
    }
    public let days: [Day]
    /// Week title forms for stage 3b: „14.–20. Dezember 2026“, „14.–20. Dez. 2026“, „14.–20.12.2026“.
    /// A day sheet has none: its title is the month line below the number.
    public let titles: [String]
    /// The ISO week shown as „KW 51“. Only when the seven days are exactly an ISO
    /// week; a display week that starts on another day shows no week number.
    public let isoWeek: CivilDate?
    public let weekHeading: String
    let weekAccessibleFormat: String
    /// The month whose artwork the sheet shows: the month of the day, or of the
    /// week's Thursday (the week of 28 December to 3 January shows December).
    public let artworkMonth: SheetMonth
    /// Label of the free notes field of a week planner, e.g. „Notizen“.
    public let notesWord: String

    public var isWeek: Bool { days.count == 7 }

    public var weekNumber: Int? {
        guard case let .week(_,w)? = isoWeek?.granule else { return nil }
        return w
    }
    public var weekLabel: String? { weekNumber.map { "\(weekHeading) \($0)" } }
    public var weekAccessibleName: String? {
        guard case let .week(y,w)? = isoWeek?.granule else { return nil }
        return weekAccessibleFormat.replacingOccurrences(of:"{w}",with:String(w)).replacingOccurrences(of:"{y}",with:String(y))
    }
    /// Accessible name of the whole sheet.
    public var accessibleTitle: String {
        isWeek ? titles[0] + (weekAccessibleName.map { ", " + $0 } ?? "") : "\(days[0].wide), \(days[0].number). \(days[0].monthName) \(days[0].year)"
    }

    /// One day.
    public init(day: CivilDate,bridge: CalendarBridge) throws {
        guard day.granule.kind == .day else { throw GraphicsError.invalidAnchor }
        try self.init(first:day,count:1,bridge:bridge,iso:nil)
    }
    /// The display week containing `day`, starting on the bridge's first weekday.
    public init(weekContaining day: CivilDate,bridge: CalendarBridge) throws {
        guard day.granule.kind == .day else { throw GraphicsError.invalidAnchor }
        let back = (try bridge.weekday(of:day).rawValue-bridge.displayFirstWeekday.rawValue+7)%7
        try self.init(first:try bridge.day(after:day,offset:-back),count:7,bridge:bridge,iso:nil)
    }
    /// An ISO week, Monday to Sunday, whatever the display week start.
    public init(isoWeek week: CivilDate,bridge: CalendarBridge) throws {
        guard week.granule.kind == .week else { throw GraphicsError.invalidAnchor }
        try self.init(first:try bridge.coverage(of:week).first,count:7,bridge:bridge,iso:week)
    }

    private init(first: CivilDate,count: Int,bridge: CalendarBridge,iso: CivilDate?) throws {
        let language = String(bridge.localeIdentifier.prefix(2))
        guard let words = SheetMonth.weekWords[language] else { throw GraphicsError.unsupportedMode }
        // Weekday symbols in Sunday-first order, so any day finds its own.
        let sundayFirst = CalendarBridge(localeIdentifier:bridge.localeIdentifier,displayFirstWeekday:.sunday)
        var forms: [WeekdaySymbolForm: [String]] = [:]
        for form in WeekdaySymbolForm.allCases {
            let values = sundayFirst.weekdaySymbols(form:form)
            guard values.count == 7, values.allSatisfy({ !$0.isEmpty }) else { throw GraphicsError.invalidText }
            forms[form] = form == .wide ? values : values.map { $0.uppercased() }
        }
        var days: [Day] = []
        for i in 0..<count {
            let date = i == 0 ? first : try bridge.day(after:first,offset:i)
            guard case let .day(y,m,n) = date.granule else { throw GraphicsError.invalidAnchor }
            let weekday = try bridge.weekday(of:date)
            let month = try CivilDate(calendarSystem:date.calendarSystem,granule:.month(year:y,month:m))
            let k = weekday.rawValue-1
            days.append(Day(date:date,number:n,weekday:weekday,wide:forms[.wide]![k],short:forms[.short]![k],
                            narrow:forms[.narrow]![k],monthName:try bridge.monthName(month,abbreviated:false),
                            monthAbbreviation:try bridge.monthName(month,abbreviated:true),year:String(y)))
        }
        self.days = days
        // ISO week: given, or the week of the window when the window is exactly that week.
        var week = iso
        if week == nil, count == 7, days[0].weekday == .monday { week = try bridge.isoWeek(of:days[3].date) }
        isoWeek = week
        weekHeading = words.heading
        weekAccessibleFormat = words.accessible
        titles = count == 7 ? try ["yMMMMd","yMMMd","yMd"].map {
            try bridge.dayRangeTitle(first:days[0].date,last:days[6].date,template:$0)
        } : []
        // Artwork: the month of the Thursday (week) or of the day.
        let anchor = count == 7 ? days.first { $0.weekday == .thursday }!.date : first
        guard case let .day(ay,am,_) = anchor.granule else { throw GraphicsError.invalidAnchor }
        artworkMonth = try SheetMonth(month:CivilDate(calendarSystem:anchor.calendarSystem,granule:.month(year:ay,month:am)),
                                      bridge:bridge)
        notesWord = ["de": "Notizen", "en": "Notes", "fr": "Notes", "pl": "Notatki"][language] ?? "Notes"
    }
}

/// One line of a day's content: an optional time („9:30“) in a measured,
/// right-aligned column, and the text. Never truncated or wrapped (E2 §4.1).
public struct SheetEntry: Equatable, Sendable {
    public let time: String?
    public let text: String
    public init(_ text: String,time: String? = nil) {
        self.text = text; self.time = time
    }
    /// A line with a leading clock time, „9:30 Zahnarzt“, splits into time and text.
    public static func parsing(_ line: String) -> SheetEntry {
        let parts = line.split(separator:" ",maxSplits:1)
        guard parts.count == 2 else { return SheetEntry(line) }
        let clock = parts[0].split(separator:":",omittingEmptySubsequences:false)
        guard clock.count == 2, (1...2).contains(clock[0].count), clock[1].count == 2,
              let h = Int(clock[0]), let m = Int(clock[1]), (0...23).contains(h), (0...59).contains(m)
        else { return SheetEntry(line) }
        return SheetEntry(String(parts[1]),time:String(parts[0]))
    }
}

/// What a day or week sheet shows beyond the dates.
public struct DayWeekSheetContent: Sendable {
    public var holidays: [CivilDate: [String]]
    public var marks: [CivilDate: [AnnotationMark]]
    public var entries: [CivilDate: [SheetEntry]]
    /// Weekdays whose numbers are drawn in the emphasis colour (Sunday by default).
    public var emphasizedWeekdays: Set<Weekday>
    public init(holidays: [CivilDate: [String]] = [:],marks: [CivilDate: [AnnotationMark]] = [:],
                entries: [CivilDate: [SheetEntry]] = [:],emphasizedWeekdays: Set<Weekday> = [.sunday]) {
        self.holidays = holidays; self.marks = marks; self.entries = entries; self.emphasizedWeekdays = emphasizedWeekdays
    }

    func validate(days: Set<CivilDate>) throws {
        guard Set(holidays.keys).isSubset(of:days), Set(marks.keys).isSubset(of:days), Set(entries.keys).isSubset(of:days)
        else { throw GraphicsError.invalidAnchor }
        guard marks.values.allSatisfy({ (1...3).contains($0.count) }) else { throw GraphicsError.annotationOverflow }
        guard holidays.values.allSatisfy({ !$0.isEmpty && $0.allSatisfy { !$0.isEmpty && $0.count <= 80 } }),
              entries.values.allSatisfy({ (1...12).contains($0.count) && $0.allSatisfy {
                  !$0.text.isEmpty && $0.text.count <= 80 && ($0.time.map { !$0.isEmpty && $0.count <= 12 } ?? true) } })
        else { throw GraphicsError.invalidText }
    }
}
