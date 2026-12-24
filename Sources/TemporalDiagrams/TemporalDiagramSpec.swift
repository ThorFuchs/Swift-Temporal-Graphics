// SPDX-License-Identifier: Apache-2.0
import DiagramKit
import Foundation
import TemporalCore
import TemporalDesign
import TemporalFoundation
import TemporalGraphics

/// A parsed `*.temporal.json` document: one native calendar profile with its period, presentation
/// and content, ready to project and lay out.
///
/// The document names one of the ten geometry profiles of TG04–TG08, one of the four TG10 and TG11
/// sheet profiles or one of the twenty-three TG12 figures, and nothing else:
///
/// ```json
/// {
///   "profile": "calendar.month-grid",
///   "period": "2026-12",
///   "locale": "de_DE",
///   "theme": "editorial",
///   "highlight": { "days": ["2026-12-16"], "ranges": [["2026-12-07", "2026-12-09"]] }
/// }
/// ```
///
/// See `Design/TG09-Diagram-Engine.md` for every key. Unknown keys are rejected, so a typo never
/// draws a different calendar silently.
public struct TemporalDiagramSpec: Sendable {
    /// The admitted geometry profiles, by catalogue identifier.
    public enum Profile: String, CaseIterable, Sendable {
        case monthGrid = "calendar.month-grid"
        case monthFolio = "calendar.month-folio"
        case multiMonth = "calendar.multi-month"
        case quarter = "calendar.quarter"
        case halfYear = "calendar.half-year"
        case year = "calendar.year"
        case dayCard = "calendar.day-card"
        case dayFolio = "calendar.day-folio"
        case weekStrip = "calendar.week-strip"
        case weekGrid = "calendar.week-grid"
        /// TG10 month sheet on one base unit u, with image zones (``TemporalSheetOptions``).
        case sheetMonth = "calendar.sheet-month"
        /// TG10 year view: twelve month tiles on one u, column choice by the sheet's shape.
        case sheetYear = "calendar.sheet-year"
        /// TG11 day sheet: day card or day folio on the same u (draft E2).
        case sheetDay = "calendar.sheet-day"
        /// TG11 week sheet: week grid (7 × 1 or 4 + 3) or week strip.
        case sheetWeek = "calendar.sheet-week"
        // TG12: long periods, hours, entries, wheels and clocks (``CivilFigure``).
        case continuousWeekGrid = "calendar.continuous-week-grid"
        case yearWeekGrid = "calendar.year-week-grid"
        case multiYear = "calendar.multi-year"
        case yearDayMatrix = "calendar.year-day-matrix"
        case periodStrip = "calendar.period-strip"
        case periodGrid = "calendar.period-grid"
        case periodPanels = "calendar.period-panels"
        case radialWeek = "calendar.radial-week"
        case radialYear = "calendar.radial-year"
        case layeredYearWheel = "calendar.layered-year-wheel"
        case dayHourGrid = "calendar.day-hour-grid"
        case weekHourMatrix = "calendar.week-hour-matrix"
        case dayAgenda = "calendar.day-agenda"
        case multiDayAgenda = "calendar.multi-day-agenda"
        case weekTimetable = "calendar.week-timetable"
        case agendaList = "calendar.agenda-list"
        case dayCycle = "clock.day-cycle"
        case analogClock = "clock.analog"
        case digitalClock = "clock.digital"
        case worldClock = "clock.world"
        case monthList = "calendar.month-list"
        case annualTrackMatrix = "astronomy.annual-track-matrix"
        case monthEventAgenda = "astronomy.month-event-agenda"

        /// Whether the profile is a TG10/TG11 sheet with a `sheet` object.
        public var isSheet: Bool { [.sheetMonth, .sheetYear, .sheetDay, .sheetWeek].contains(self) }
        var sheetKind: TemporalSheetOptions.Kind? {
            switch self {
            case .sheetMonth: .month
            case .sheetYear: .year
            case .sheetDay: .day
            case .sheetWeek: .week
            default: nil
            }
        }
    }

    /// The period, already checked against the profile.
    public enum Period: Sendable {
        case month(CivilDate)
        case facet(MonthFacetPeriod)
        case dayWeek(DayWeekContext)
        /// A Gregorian year of twelve months (`calendar.sheet-year`).
        case year(Int)
        /// A TG12 figure, which holds its period and its content. ``content`` is then `structure`.
        case figure(CivilFigure)
    }

    /// What the cells carry. At most one mode per document.
    public enum Content: Sendable {
        case structure
        case highlight(days: Set<CivilDate>, ranges: [CivilDateRange])
        case annotation([CivilDate: [AnnotationMark]])
        case content([CivilDate: [String]])
    }

    /// The calendar profile to draw.
    public let profile: Profile
    /// The resolved period: a month, a month facet (calendar or fiscal) or a day or week.
    public let period: Period
    /// How the locale presents the Gregorian calendar, such as names and the display week start.
    public let presentation: GregorianPresentation
    /// The explicit theme, or nil to follow the request's appearance.
    public let theme: ThemeName?
    /// Weekdays drawn muted, such as weekends.
    public let mutedWeekdays: Set<Weekday>
    /// The direction of week strips.
    public let orientation: WeekStripOrientation
    /// What the calendar carries beyond its structure.
    public let content: Content
    /// The explicit size, or nil for the request's chart size or the profile default.
    public let size: Size?
    /// The TG10 sheet options of `calendar.sheet-month` and `calendar.sheet-year`, else nil.
    public let sheet: TemporalSheetOptions?
    /// The title of a TG12 figure in place of the one that follows from its period.
    public let title: String?

    /// The theme for `appearance` when the document sets none: editorial on light, midnight on dark.
    public func theme(for appearance: DiagramAppearance) -> ThemeName {
        theme ?? (appearance == .dark ? .midnight : .editorial)
    }

    /// The keys a document may hold.
    static let keys: Set<String> = ["$schema", "description", "profile", "period", "locale", "firstWeekday", "theme",
                                    "mutedWeekdays", "orientation", "size", "highlight", "annotations", "content", "sheet"]

    /// Parses a document.
    /// - Throws: ``TemporalSpecError`` with the JSON pointer of the offending value.
    public init(json source: String) throws(TemporalSpecError) {
        let root: JSONValue
        do {
            root = try JSONDecoder().decode(JSONValue.self, from: Data(source.utf8))
        } catch {
            throw TemporalSpecError("the source is not valid JSON")
        }
        let object = try root.object(at: "")
        let profileName = try object.required("profile", at: "").string(at: "/profile")
        guard let profile = Profile(rawValue: profileName) else {
            throw TemporalSpecError("unknown profile \(profileName); expected one of "
                                    + Profile.allCases.map(\.rawValue).joined(separator: ", "), at: "/profile")
        }
        self.profile = profile
        let keys = Self.figureKeys(profile) ?? Self.keys
        for key in object.keys.sorted() where !keys.contains(key) {
            // A key of another profile is named as such, so it does not look like a typo.
            let known = Self.keys.contains(key) || Self.newKeys.contains(key)
            throw TemporalSpecError(known ? "\(profileName) has no \(key)" : "unknown key", at: "/" + Self.escape(key))
        }

        let localeName = try object["locale"]?.string(at: "/locale") ?? GregorianPresentationLocale.enUS.rawValue
        guard let locale = GregorianPresentationLocale(rawValue: localeName) else {
            throw TemporalSpecError("unsupported locale \(localeName); expected one of "
                                    + GregorianPresentationLocale.allCases.map(\.rawValue).joined(separator: ", "), at: "/locale")
        }
        let firstWeekday = try object["firstWeekday"].map { value throws(TemporalSpecError) in
            try Self.weekday(value, at: "/firstWeekday")
        }
        do {
            presentation = try GregorianPresentation(locale: locale, firstWeekday: firstWeekday)
        } catch {
            throw TemporalSpecError("the locale has no first weekday", at: "/locale")
        }

        if let value = object["theme"] {
            let name = try value.string(at: "/theme")
            guard let theme = ThemeName(rawValue: name) else {
                throw TemporalSpecError("unknown theme \(name); expected one of "
                                        + ThemeName.allCases.map(\.rawValue).joined(separator: ", "), at: "/theme")
            }
            self.theme = theme
        } else {
            theme = nil
        }

        if let value = object["mutedWeekdays"] {
            var muted: Set<Weekday> = []
            for (index, item) in try value.array(at: "/mutedWeekdays").enumerated() {
                muted.insert(try Self.weekday(item, at: "/mutedWeekdays/\(index)"))
            }
            mutedWeekdays = muted
        } else {
            mutedWeekdays = [.saturday, .sunday]
        }

        if let value = object["orientation"] {
            guard profile == .weekStrip else {
                throw TemporalSpecError("only calendar.week-strip has an orientation", at: "/orientation")
            }
            let name = try value.string(at: "/orientation")
            guard let orientation = WeekStripOrientation(rawValue: name) else {
                throw TemporalSpecError("orientation must be horizontal or vertical", at: "/orientation")
            }
            self.orientation = orientation
        } else {
            orientation = .horizontal
        }

        if let value = object["size"] {
            let size = try value.object(at: "/size")
            for key in size.keys.sorted() where key != "width" && key != "height" {
                throw TemporalSpecError("unknown key", at: "/size/" + Self.escape(key))
            }
            let width = try size.required("width", at: "/size").number(at: "/size/width")
            let height = try size.required("height", at: "/size").number(at: "/size/height")
            for (name, extent) in [("width", width), ("height", height)] where !(extent > 0 && extent <= 16_384) {
                throw TemporalSpecError("must be greater than 0 and at most 16384 points", at: "/size/\(name)")
            }
            self.size = Size(width: width, height: height)
        } else {
            size = nil
        }

        if Self.figureKeys(profile) != nil {
            title = try object["title"].map { value throws(TemporalSpecError) in try Self.line(value, at: "/title") }
            period = .figure(try Self.figure(profile, object, presentation: presentation))
            sheet = nil
            content = .structure
            return
        }
        title = nil
        period = try Self.period(object.required("period", at: ""), profile: profile)

        if let value = object["sheet"] {
            guard profile.isSheet else {
                throw TemporalSpecError("only sheet profiles have sheet options", at: "/sheet")
            }
            sheet = try TemporalSheetOptions(value, kind: profile.sheetKind!)
        } else {
            sheet = profile.sheetKind.map { TemporalSheetOptions.standard($0) }
        }
        if profile.isSheet, object["mutedWeekdays"] != nil {
            throw TemporalSpecError("sheets emphasise weekdays with sheet.emphasizedWeekdays", at: "/mutedWeekdays")
        }

        let modes = ["highlight", "annotations", "content"].filter { object[$0] != nil }
        guard modes.count <= 1 else {
            throw TemporalSpecError("highlight, annotations and content exclude each other", at: "/" + modes[1])
        }
        if profile == .sheetYear, let mode = modes.first {
            throw TemporalSpecError("calendar.sheet-year carries no \(mode) yet", at: "/" + mode)
        }
        if [.sheetDay, .sheetWeek].contains(profile), modes.first == "highlight" {
            throw TemporalSpecError("day and week sheets carry no highlight", at: "/highlight")
        }
        if let value = object["highlight"] {
            content = try Self.highlight(value)
        } else if let value = object["annotations"] {
            content = try Self.annotations(value)
        } else if let value = object["content"] {
            guard [.monthFolio, .dayFolio, .weekGrid, .sheetMonth, .sheetDay, .sheetWeek].contains(profile) else {
                throw TemporalSpecError("only calendar.month-folio, calendar.day-folio, calendar.week-grid and the month, day and week sheets carry content",
                                        at: "/content")
            }
            if profile == .sheetDay, sheet?.dayWeekPreset.view != .dayFolio {
                throw TemporalSpecError("day entries need the preset day-folio", at: "/content")
            }
            if profile == .sheetWeek, sheet?.dayWeekPreset.arrangement == .horizontal {
                throw TemporalSpecError("a horizontal week strip has no room for entries", at: "/content")
            }
            content = try Self.content(value, profile: profile)
        } else {
            content = .structure
        }
    }

    // MARK: Periods

    private static func period(_ value: JSONValue, profile: Profile) throws(TemporalSpecError) -> Period {
        let at = "/period"
        switch profile {
        case .monthGrid, .monthFolio, .sheetMonth:
            return .month(try month(value.string(at: at), at: at))
        case .sheetYear:
            guard let year = Self.integer(Substring(try value.string(at: at)), digits: 4), (1600...9999).contains(year) else {
                throw TemporalSpecError("expected a year such as 2027", at: at)
            }
            return .year(year)
        case .multiMonth:
            let range = try value.object(at: at)
            try only(["first", "last"], in: range, at: at)
            let first = try month(range.required("first", at: at).string(at: at + "/first"), at: at + "/first")
            let last = try month(range.required("last", at: at).string(at: at + "/last"), at: at + "/last")
            guard case let .month(y1, m1) = first.granule, case let .month(y2, m2) = last.granule,
                  (2...12).contains(y2 * 12 + m2 - (y1 * 12 + m1) + 1) else {
                throw TemporalSpecError("a multi-month period spans 2 to 12 months", at: at)
            }
            return .facet(.months(try civil(at: at) { try CivilDateRange(first: first, last: last) }))
        case .quarter, .halfYear, .year:
            if case .object(let object) = value { return .facet(try fiscal(object, profile: profile)) }
            let text = try value.string(at: at)
            switch profile {
            case .quarter:
                let parts = text.split(separator: "-", omittingEmptySubsequences: false)
                guard parts.count == 2, let year = Self.integer(parts[0], digits: 4), parts[1].count == 2,
                      parts[1].first == "Q", let quarter = Int(parts[1].dropFirst()) else {
                    throw TemporalSpecError("expected a quarter such as 2026-Q4", at: at)
                }
                return .facet(.quarter(try civil(at: at) { try CivilDate(calendarSystem: .gregorianISO, granule: .quarter(year: year, quarter: quarter)) }))
            case .halfYear:
                let parts = text.split(separator: "-", omittingEmptySubsequences: false)
                guard parts.count == 2, let year = Self.integer(parts[0], digits: 4), parts[1].count == 2,
                      parts[1].first == "H", let number = Int(parts[1].dropFirst()), let half = GregorianHalf(rawValue: number) else {
                    throw TemporalSpecError("expected a half-year such as 2026-H2", at: at)
                }
                return .facet(.halfYear(year: try civil(at: at) { try CivilDate(calendarSystem: .gregorianISO, granule: .year(year)) },
                                        half: half))
            default:
                guard let year = Self.integer(Substring(text), digits: 4) else {
                    throw TemporalSpecError("expected a year such as 2026", at: at)
                }
                return .facet(.year(try civil(at: at) { try CivilDate(calendarSystem: .gregorianISO, granule: .year(year)) }))
            }
        case .dayCard, .dayFolio, .sheetDay:
            return .dayWeek(.day(try day(value.string(at: at), at: at)))
        case .weekStrip, .weekGrid, .sheetWeek:
            if case .object(let object) = value {
                try only(["weekContaining"], in: object, at: at)
                let containing = try object.required("weekContaining", at: at).string(at: at + "/weekContaining")
                return .dayWeek(.displayWeek(containing: try day(containing, at: at + "/weekContaining")))
            }
            let text = try value.string(at: at)
            let parts = text.split(separator: "-", omittingEmptySubsequences: false)
            guard parts.count == 2, let year = Self.integer(parts[0], digits: 4), parts[1].count == 3,
                  parts[1].first == "W", let week = Self.integer(parts[1].dropFirst(), digits: 2) else {
                throw TemporalSpecError("expected an ISO week such as 2026-W51, or {\"weekContaining\": \"2026-12-16\"}", at: at)
            }
            return .dayWeek(.isoWeek(try civil(at: at) { try CivilDate(calendarSystem: .gregorianISO, granule: .week(weekYear: year, week: week)) }))
        default:
            throw TemporalSpecError("\(profile.rawValue) reads its period elsewhere", at: at)
        }
    }

    /// `{"fiscalYear": 2024, "startMonth": 4, "naming": "endYear", "quarter": 4}`
    private static func fiscal(_ object: [String: JSONValue], profile: Profile) throws(TemporalSpecError) -> MonthFacetPeriod {
        let at = "/period"
        var allowed: Set<String> = ["fiscalYear", "startMonth", "naming"]
        if profile == .quarter { allowed.insert("quarter") }
        if profile == .halfYear { allowed.insert("half") }
        try only(allowed, in: object, at: at)
        let startMonth = try object.required("startMonth", at: at).integer(at: at + "/startMonth")
        let labelYear = try object.required("fiscalYear", at: at).integer(at: at + "/fiscalYear")
        let namingName = try object["naming"]?.string(at: at + "/naming") ?? FiscalYearNaming.endYear.rawValue
        guard let naming = FiscalYearNaming(rawValue: namingName) else {
            throw TemporalSpecError("naming must be startYear or endYear", at: at + "/naming")
        }
        let calendar: FiscalCalendar
        do { calendar = try FiscalCalendar(startMonth: startMonth) } catch {
            throw TemporalSpecError("startMonth must be 1 to 12", at: at + "/startMonth")
        }
        let year: FiscalYear
        do { year = try FiscalYear(calendar: calendar, labelYear: labelYear, naming: naming) } catch {
            throw TemporalSpecError("the fiscal year must lie between 1600 and 9999", at: at + "/fiscalYear")
        }
        let period: FiscalPeriod
        switch profile {
        case .quarter:
            let quarter = try object.required("quarter", at: at).integer(at: at + "/quarter")
            do { period = .quarter(try FiscalQuarter(year: year, quarter: quarter)) } catch {
                throw TemporalSpecError("quarter must be 1 to 4", at: at + "/quarter")
            }
        case .halfYear:
            let half = try object.required("half", at: at).integer(at: at + "/half")
            do { period = .halfYear(try FiscalHalfYear(year: year, half: half)) } catch {
                throw TemporalSpecError("half must be 1 or 2", at: at + "/half")
            }
        default:
            period = .year(year)
        }
        do { _ = try period.months() } catch {
            throw TemporalSpecError("the fiscal period leaves the supported years 1600 to 9999", at: at)
        }
        return .fiscal(period, naming: naming)
    }

    // MARK: Content

    private static func highlight(_ value: JSONValue) throws(TemporalSpecError) -> Content {
        let at = "/highlight"
        let object = try value.object(at: at)
        try only(["days", "ranges"], in: object, at: at)
        var days: Set<CivilDate> = []
        for (index, item) in try (object["days"]?.array(at: at + "/days") ?? []).enumerated() {
            let pointer = at + "/days/\(index)"
            days.insert(try day(item.string(at: pointer), at: pointer))
        }
        var ranges: [CivilDateRange] = []
        for (index, item) in try (object["ranges"]?.array(at: at + "/ranges") ?? []).enumerated() {
            let pointer = at + "/ranges/\(index)"
            let pair = try item.array(at: pointer)
            guard pair.count == 2 else { throw TemporalSpecError("a range is [first, last]", at: pointer) }
            let first = try day(pair[0].string(at: pointer + "/0"), at: pointer + "/0")
            let last = try day(pair[1].string(at: pointer + "/1"), at: pointer + "/1")
            ranges.append(try civil(at: pointer) { try CivilDateRange(first: first, last: last) })
        }
        return .highlight(days: days, ranges: ranges)
    }

    private static func annotations(_ value: JSONValue) throws(TemporalSpecError) -> Content {
        .annotation(try marks(value) { key, pointer throws(TemporalSpecError) in try day(key, at: pointer) })
    }

    private static func content(_ value: JSONValue, profile: Profile) throws(TemporalSpecError) -> Content {
        let limit = switch profile { case .dayFolio: 3; case .sheetDay: 12; case .sheetWeek: 6; default: 2 }
        return .content(try lines(value, limit: limit, of: "a day of \(profile.rawValue)") { key, pointer throws(TemporalSpecError) in try day(key, at: pointer) })
    }

    /// `annotations`: one to three marks for every key.
    static func marks<Key: Hashable>(_ value: JSONValue, unit: String = "a day",
                                     key parse: (String, String) throws(TemporalSpecError) -> Key) throws(TemporalSpecError) -> [Key: [AnnotationMark]] {
        let at = "/annotations"
        var result: [Key: [AnnotationMark]] = [:]
        for (key, item) in try value.object(at: at).sorted(by: { $0.key < $1.key }) {
            let pointer = at + "/" + escape(key), place = try parse(key, pointer)
            var marks: [AnnotationMark] = []
            for (index, value) in try item.array(at: pointer).enumerated() { marks.append(try mark(value, at: pointer + "/\(index)")) }
            guard (1...3).contains(marks.count) else { throw TemporalSpecError("\(unit) carries 1 to 3 marks", at: pointer) }
            result[place] = marks
        }
        return result
    }

    /// `content`: one to `limit` lines for every key.
    static func lines<Key: Hashable>(_ value: JSONValue, limit: Int, of unit: String,
                                     key parse: (String, String) throws(TemporalSpecError) -> Key) throws(TemporalSpecError) -> [Key: [String]] {
        let at = "/content"
        var result: [Key: [String]] = [:]
        for (key, item) in try value.object(at: at).sorted(by: { $0.key < $1.key }) {
            let pointer = at + "/" + escape(key), place = try parse(key, pointer)
            var lines: [String] = []
            for (index, value) in try item.array(at: pointer).enumerated() { lines.append(try line(value, at: pointer + "/\(index)")) }
            guard (1...limit).contains(lines.count) else {
                throw TemporalSpecError("\(unit) carries \(limit == 1 ? "1 line" : "1 to \(limit) lines")", at: pointer)
            }
            result[place] = lines
        }
        return result
    }

    // MARK: Values

    static func mark(_ value: JSONValue, at pointer: String) throws(TemporalSpecError) -> AnnotationMark {
        guard let mark = AnnotationMark(rawValue: try value.string(at: pointer)) else {
            throw TemporalSpecError("a mark is accent, warm or secondary", at: pointer)
        }
        return mark
    }

    static func line(_ value: JSONValue, at pointer: String) throws(TemporalSpecError) -> String {
        let text = try value.string(at: pointer)
        guard !text.isEmpty, !text.contains("\n"), !text.contains("\r") else {
            throw TemporalSpecError("a line is non-empty text without line breaks", at: pointer)
        }
        return text
    }

    static func weekday(_ value: JSONValue, at pointer: String) throws(TemporalSpecError) -> Weekday {
        let names: [String: Weekday] = ["sunday": .sunday, "monday": .monday, "tuesday": .tuesday, "wednesday": .wednesday,
                                        "thursday": .thursday, "friday": .friday, "saturday": .saturday]
        guard let weekday = names[try value.string(at: pointer)] else {
            throw TemporalSpecError("expected a weekday such as monday", at: pointer)
        }
        return weekday
    }

    /// `YYYY-MM-DD`
    static func day(_ text: String, at pointer: String) throws(TemporalSpecError) -> CivilDate {
        let parts = text.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3, let year = integer(parts[0], digits: 4), let month = integer(parts[1], digits: 2),
              let day = integer(parts[2], digits: 2) else {
            throw TemporalSpecError("expected a date such as 2026-12-16", at: pointer)
        }
        return try civil(at: pointer) { try CivilDate(calendarSystem: .gregorianISO, granule: .day(year: year, month: month, day: day)) }
    }

    /// `YYYY-MM`
    static func month(_ text: String, at pointer: String) throws(TemporalSpecError) -> CivilDate {
        let parts = text.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 2, let year = integer(parts[0], digits: 4), let month = integer(parts[1], digits: 2) else {
            throw TemporalSpecError("expected a month such as 2026-12", at: pointer)
        }
        return try civil(at: pointer) { try CivilDate(calendarSystem: .gregorianISO, granule: .month(year: year, month: month)) }
    }

    static func integer(_ text: Substring, digits: Int) -> Int? {
        guard text.utf8.count == digits, text.utf8.allSatisfy({ (UInt8(ascii: "0")...UInt8(ascii: "9")).contains($0) })
        else { return nil }
        return Int(text)
    }

    static func civil<T>(at pointer: String, _ body: () throws -> T) throws(TemporalSpecError) -> T {
        do { return try body() } catch {
            throw TemporalSpecError("not a valid date in 1600 to 9999, or a reversed range", at: pointer)
        }
    }

    static func only(_ keys: Set<String>, in object: [String: JSONValue], at pointer: String) throws(TemporalSpecError) {
        for key in object.keys.sorted() where !keys.contains(key) {
            throw TemporalSpecError("unknown key", at: pointer + "/" + escape(key))
        }
    }

    /// RFC 6901 escaping of one reference token.
    static func escape(_ key: String) -> String {
        key.replacingOccurrences(of: "~", with: "~0").replacingOccurrences(of: "/", with: "~1")
    }
}

/// Why a `*.temporal.json` document was rejected: a reason and the JSON pointer of the value.
public struct TemporalSpecError: Error, Equatable, Sendable, CustomStringConvertible {
    /// What is wrong with the value.
    public let message: String
    /// The RFC 6901 pointer of the offending value; empty for the whole document.
    public let pointer: String

    /// Creates an error for the value at `pointer`.
    public init(_ message: String, at pointer: String = "") {
        self.message = message
        self.pointer = pointer
    }

    /// The message, followed by the pointer when there is one.
    public var description: String { pointer.isEmpty ? message : "\(message) at \(pointer)" }
}

/// A JSON value, decoded strictly: booleans are never numbers and numbers never booleans.
enum JSONValue: Decodable, Sendable {
    case null, bool(Bool), number(Double), string(String), array([JSONValue]), object([String: JSONValue])

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() { self = .null }
        else if let value = try? container.decode(Bool.self) { self = .bool(value) }
        else if let value = try? container.decode(Double.self) { self = .number(value) }
        else if let value = try? container.decode(String.self) { self = .string(value) }
        else if let value = try? container.decode([JSONValue].self) { self = .array(value) }
        else { self = .object(try container.decode([String: JSONValue].self)) }
    }

    private var kind: String {
        switch self {
        case .null: "null"
        case .bool: "a boolean"
        case .number: "a number"
        case .string: "a string"
        case .array: "an array"
        case .object: "an object"
        }
    }

    func object(at pointer: String) throws(TemporalSpecError) -> [String: JSONValue] {
        guard case .object(let value) = self else { throw TemporalSpecError("expected an object, found \(kind)", at: pointer) }
        return value
    }

    func array(at pointer: String) throws(TemporalSpecError) -> [JSONValue] {
        guard case .array(let value) = self else { throw TemporalSpecError("expected an array, found \(kind)", at: pointer) }
        return value
    }

    func string(at pointer: String) throws(TemporalSpecError) -> String {
        guard case .string(let value) = self else { throw TemporalSpecError("expected a string, found \(kind)", at: pointer) }
        return value
    }

    func number(at pointer: String) throws(TemporalSpecError) -> Double {
        guard case .number(let value) = self, value.isFinite else {
            throw TemporalSpecError("expected a number, found \(kind)", at: pointer)
        }
        return value
    }

    func integer(at pointer: String) throws(TemporalSpecError) -> Int {
        let value = try number(at: pointer)
        guard value.rounded() == value, abs(value) <= 1_000_000 else { throw TemporalSpecError("expected an integer", at: pointer) }
        return Int(value)
    }
}

extension Dictionary where Key == String, Value == JSONValue {
    func required(_ key: String, at pointer: String) throws(TemporalSpecError) -> JSONValue {
        guard let value = self[key] else { throw TemporalSpecError("missing key \(key)", at: pointer) }
        return value
    }
}
