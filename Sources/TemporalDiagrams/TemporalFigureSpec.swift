// SPDX-License-Identifier: Apache-2.0
import Foundation
import TemporalCore
import TemporalFoundation
import TemporalGraphics

/// The TG12 profiles of a `*.temporal.json` document. Every profile has its own set of keys;
/// see `Design/TG12-Civil-Figures.md`.
extension TemporalDiagramSpec {
    /// Keys that only TG12 profiles know.
    static let newKeys: Set<String> = ["title", "entries", "hours", "weekdays", "time", "times", "spans", "marks", "angle", "tracks", "events", "note"]

    /// The keys of a TG12 profile, or nil for the profiles before it.
    static func figureKeys(_ profile: Profile) -> Set<String>? {
        let own: Set<String>
        switch profile {
        case .continuousWeekGrid, .yearDayMatrix, .periodStrip, .radialWeek: own = ["period", "highlight", "annotations", "mutedWeekdays"]
        case .yearWeekGrid, .multiYear, .periodGrid, .layeredYearWheel: own = ["period", "highlight", "annotations"]
        case .radialYear: own = ["period", "highlight", "annotations", "angle"]
        case .periodPanels: own = ["period", "highlight", "annotations", "content"]
        case .dayHourGrid: own = ["period", "highlight", "annotations", "content"]
        case .weekHourMatrix: own = ["period", "highlight", "annotations", "content", "mutedWeekdays"]
        case .dayAgenda, .multiDayAgenda: own = ["period", "entries", "hours"]
        case .weekTimetable: own = ["period", "entries", "hours", "weekdays"]
        case .agendaList: own = ["period", "entries"]
        case .dayCycle: own = ["spans", "marks"]
        case .analogClock, .digitalClock: own = ["time"]
        case .worldClock: own = ["times"]
        case .monthList: own = ["period", "highlight", "annotations", "content", "mutedWeekdays"]
        case .annualTrackMatrix, .monthEventAgenda: own = ["period", "tracks", "events", "note"]
        default: return nil
        }
        return own.union(["$schema", "description", "profile", "locale", "firstWeekday", "theme", "size", "title"])
    }

    static func figure(_ profile: Profile, _ object: [String: JSONValue],
                       presentation: GregorianPresentation) throws(TemporalSpecError) -> CivilFigure {
        let modes = ["highlight", "annotations", "content"].filter { object[$0] != nil }
        guard modes.count <= 1 else {
            throw TemporalSpecError("highlight, annotations and content exclude each other", at: "/" + modes[1])
        }
        switch profile {
        case .continuousWeekGrid:
            let range = try span(object)
            guard range.first.granule.kind == .day else { throw TemporalSpecError("expected days such as 2026-12-16", at: "/period") }
            return .continuousWeeks(range, try periodContent(object, profile, .day))
        case .yearWeekGrid:
            let year = try year(object)
            return .yearWeeks(year...year, try periodContent(object, profile, .day))
        case .multiYear:
            let range = try span(object)
            guard case let .year(a) = range.first.granule, case let .year(b) = range.last.granule, (2...6).contains(b - a + 1) else {
                throw TemporalSpecError("a multi-year period spans 2 to 6 years", at: "/period")
            }
            return .yearWeeks(a...b, try periodContent(object, profile, .day))
        case .yearDayMatrix: return .yearDays(try year(object), try periodContent(object, profile, .day))
        case .periodStrip:
            let range = try span(object)
            return .periodStrip(range, try periodContent(object, profile, range.first.granule.kind))
        case .periodGrid, .periodPanels:
            let range = try span(object)
            guard range.first.granule.kind != .day else {
                throw TemporalSpecError("\(profile.rawValue) shows weeks, months, quarters or years", at: "/period")
            }
            let content = try periodContent(object, profile, range.first.granule.kind)
            return profile == .periodGrid ? .periodGrid(range, content) : .periodPanels(range, content)
        case .radialWeek: return .weekWheel(try week(object), try periodContent(object, profile, .day))
        case .radialYear:
            let angle = try object["angle"]?.string(at: "/angle") ?? "days"
            guard ["days", "equal"].contains(angle) else { throw TemporalSpecError("angle must be days or equal", at: "/angle") }
            return .yearWheel(try year(object), equalMonths: angle == "equal", try periodContent(object, profile, .day))
        case .layeredYearWheel: return .layeredYear(try year(object), try periodContent(object, profile, .day))
        case .dayHourGrid: return .dayHours(try dayOrNominal(object), try hourContent(object, profile, weekly: false))
        case .weekHourMatrix: return .weekHours(try week(object), try hourContent(object, profile, weekly: true))
        case .dayAgenda:
            let day = try dayOrNominal(object)
            let entries = try entries(object, column: nil)
            return .dayAgenda(day, window: try window(object, entries), entries)
        case .multiDayAgenda:
            let range = try span(object), days = try days(range)
            guard (2...10).contains(days.count) else { throw TemporalSpecError("a multi-day agenda spans 2 to 10 days", at: "/period") }
            let entries = try entries(object, column: index(in: days))
            return .multiDayAgenda(range, window: try window(object, entries), entries)
        case .weekTimetable:
            let week = try week(object), first = presentation.bridge.displayFirstWeekday.rawValue
            func place(_ day: Weekday) -> Int { (day.rawValue - first + 7) % 7 }
            var shown = (1...7).compactMap(Weekday.init(rawValue:))
            if let value = object["weekdays"] {
                shown = []
                for (index, item) in try value.array(at: "/weekdays").enumerated() {
                    let day = try weekday(item, at: "/weekdays/\(index)")
                    guard !shown.contains(day) else { throw TemporalSpecError("a weekday is listed twice", at: "/weekdays/\(index)") }
                    shown.append(day)
                }
                guard !shown.isEmpty else { throw TemporalSpecError("expected at least one weekday", at: "/weekdays") }
            }
            shown.sort { place($0) < place($1) }
            let entries = try entries(object) { value, pointer throws(TemporalSpecError) in
                guard let column = shown.firstIndex(of: try weekday(value, at: pointer)) else {
                    throw TemporalSpecError("the timetable does not show this weekday", at: pointer)
                }
                return column
            }
            return .weekTimetable(week, weekdays: shown, window: try window(object, entries), entries)
        case .agendaList:
            let range = try span(object), days = try days(range)
            let entries = try entries(object, column: days.count == 1 ? nil : index(in: days), allDay: true)
            guard !entries.isEmpty else { throw TemporalSpecError("an agenda list has at least one entry", at: "/entries") }
            return .agendaList(range, entries)
        case .dayCycle:
            guard object["spans"] == nil || object["marks"] == nil else { throw TemporalSpecError("spans and marks exclude each other", at: "/marks") }
            return .dayCycle(spans: try dialSpans(object["spans"]), marks: try dialMarks(object["marks"]))
        case .analogClock: return .analogClock(try time(object.required("time", at: ""), at: "/time"))
        case .digitalClock: return .digitalClock(try time(object.required("time", at: ""), at: "/time"))
        case .worldClock:
            var places: [PlaceTime] = []
            for (index, item) in try object.required("times", at: "").array(at: "/times").enumerated() {
                let at = "/times/\(index)", value = try item.object(at: at)
                try only(["label", "time", "note"], in: value, at: at)
                places.append(PlaceTime(place: try line(value.required("label", at: at), at: at + "/label"),
                                        time: try time(value.required("time", at: at), at: at + "/time"),
                                        note: try optionalLine(value["note"], at: at + "/note")))
            }
            guard (1...12).contains(places.count) else { throw TemporalSpecError("a world clock shows 1 to 12 places", at: "/times") }
            return .worldClock(places)
        case .monthList:
            return .monthList(try month(object), try periodContent(object, profile, .day))
        case .annualTrackMatrix:
            let year = try year(object)
            return .trackMatrix(year, try tracks(object, "\(year)") { if case .day(year, _, _) = $0.granule { true } else { false } })
        case .monthEventAgenda:
            let month = try month(object)
            guard case let .month(y, m) = month.granule else { throw TemporalSpecError("expected a month such as 2026-12", at: "/period") }
            let tracks = try tracks(object, "the month") { if case .day(y, m, _) = $0.granule { true } else { false } }
            guard !tracks.events.isEmpty else { throw TemporalSpecError("an event agenda has at least one event", at: "/events") }
            return .eventAgenda(month, tracks)
        default: throw TemporalSpecError("\(profile.rawValue) is not a TG12 profile", at: "/profile")
        }
    }

    // MARK: Periods

    /// The format says the unit: `2026-12-16`, `2026-W51`, `2026-12`, `2026-Q4` or `2026`.
    private static func unit(_ text: String, at pointer: String) throws(TemporalSpecError) -> CivilDate {
        let parts = text.split(separator: "-", omittingEmptySubsequences: false)
        if parts.count == 3 { return try day(text, at: pointer) }
        var granule: DateGranule?
        if let year = integer(parts[0], digits: 4) {
            if parts.count == 1 {
                granule = .year(year)
            } else if parts.count == 2 {
                if parts[1].first == "W", let week = integer(parts[1].dropFirst(), digits: 2) { granule = .week(weekYear: year, week: week) }
                else if parts[1].first == "Q", let quarter = integer(parts[1].dropFirst(), digits: 1) { granule = .quarter(year: year, quarter: quarter) }
                else if let month = integer(parts[1], digits: 2) { granule = .month(year: year, month: month) }
            }
        }
        guard let granule else {
            throw TemporalSpecError("expected a day, week, month, quarter or year such as 2026-12-16, 2026-W51, 2026-12, 2026-Q4 or 2026", at: pointer)
        }
        return try civil(at: pointer) { try CivilDate(calendarSystem: .gregorianISO, granule: granule) }
    }

    /// `{"first": …, "last": …}` in one unit, or a single unit.
    private static func span(_ object: [String: JSONValue]) throws(TemporalSpecError) -> CivilDateRange {
        let at = "/period", value = try object.required("period", at: "")
        if case .string(let text) = value {
            let only = try unit(text, at: at)
            return try civil(at: at) { try CivilDateRange(first: only, last: only) }
        }
        let range = try value.object(at: at)
        try only(["first", "last"], in: range, at: at)
        let first = try unit(range.required("first", at: at).string(at: at + "/first"), at: at + "/first")
        let last = try unit(range.required("last", at: at).string(at: at + "/last"), at: at + "/last")
        guard first.granule.kind == last.granule.kind else { throw TemporalSpecError("first and last have the same unit", at: at) }
        return try civil(at: at) { try CivilDateRange(first: first, last: last) }
    }

    private static func year(_ object: [String: JSONValue]) throws(TemporalSpecError) -> Int {
        let text = try object.required("period", at: "").string(at: "/period")
        guard let year = integer(Substring(text), digits: 4), (1600...9999).contains(year) else {
            throw TemporalSpecError("expected a year such as 2026", at: "/period")
        }
        return year
    }

    private static func month(_ object: [String: JSONValue]) throws(TemporalSpecError) -> CivilDate {
        try month(object.required("period", at: "").string(at: "/period"), at: "/period")
    }

    private static func dayOrNominal(_ object: [String: JSONValue]) throws(TemporalSpecError) -> CivilDate? {
        let text = try object.required("period", at: "").string(at: "/period")
        return text == "nominal" ? nil : try day(text, at: "/period")
    }

    private static func week(_ object: [String: JSONValue]) throws(TemporalSpecError) -> WeekReference {
        let at = "/period", value = try object.required("period", at: "")
        if case .object(let object) = value {
            try only(["weekContaining"], in: object, at: at)
            let pointer = at + "/weekContaining"
            return .displayWeek(containing: try day(object.required("weekContaining", at: at).string(at: pointer), at: pointer))
        }
        let text = try value.string(at: at)
        if text == "nominal" { return .nominal }
        let week = try unit(text, at: at)
        guard week.granule.kind == .week else {
            throw TemporalSpecError("expected an ISO week such as 2026-W51, {\"weekContaining\": \"2026-12-16\"} or nominal", at: at)
        }
        return .isoWeek(week)
    }

    private static func days(_ range: CivilDateRange) throws(TemporalSpecError) -> [CivilDate] {
        guard range.first.granule.kind == .day else { throw TemporalSpecError("expected days such as 2026-12-16", at: "/period") }
        do { return try CivilFigureRenderer.units(range) } catch { throw TemporalSpecError("the period is too long", at: "/period") }
    }

    // MARK: Cells

    private static func periodContent(_ object: [String: JSONValue], _ profile: Profile, _ kind: DateGranule.Kind) throws(TemporalSpecError) -> PeriodContent {
        let name = kind == .day ? "day" : "unit"
        func date(_ text: String, _ pointer: String) throws(TemporalSpecError) -> CivilDate {
            let value = try unit(text, at: pointer)
            guard value.granule.kind == kind else { throw TemporalSpecError("the figure is anchored to another unit than \(text)", at: pointer) }
            return value
        }
        var out = PeriodContent()
        if let value = object["highlight"] {
            let at = "/highlight", highlight = try value.object(at: at), list = name + "s"
            try only([list, "ranges"], in: highlight, at: at)
            for (index, item) in try (highlight[list]?.array(at: at + "/" + list) ?? []).enumerated() {
                let pointer = at + "/\(list)/\(index)"
                out.singles.insert(try date(item.string(at: pointer), pointer))
            }
            for (index, item) in try (highlight["ranges"]?.array(at: at + "/ranges") ?? []).enumerated() {
                let pointer = at + "/ranges/\(index)", pair = try pair(item, at: pointer)
                let first = try date(pair.0, pointer + "/0"), last = try date(pair.1, pointer + "/1")
                out.ranges.append(try civil(at: pointer) { try CivilDateRange(first: first, last: last) })
            }
        }
        if let value = object["annotations"] { out.marks = try marks(value, unit: "a " + name, key: date) }
        if let value = object["content"] { out.lines = try lines(value, limit: profile == .monthList ? 2 : 4, of: profile == .monthList ? "a day" : "a panel", key: date) }
        return out
    }

    /// Hours are `"09"`, in a week `"monday 09"`.
    private static func hourContent(_ object: [String: JSONValue], _ profile: Profile, weekly: Bool) throws(TemporalSpecError) -> HourContent {
        func slot(_ text: String, _ pointer: String) throws(TemporalSpecError) -> HourSlot {
            let parts = text.split(separator: " ", omittingEmptySubsequences: false)
            guard parts.count == (weekly ? 2 : 1), let hour = integer(parts[parts.count - 1], digits: 2), hour < 24 else {
                throw TemporalSpecError("expected an hour such as " + (weekly ? "monday 09" : "09"), at: pointer)
            }
            let day = weekly ? try weekday(.string(String(parts[0])), at: pointer) : nil
            return try civil(at: pointer) { try HourSlot(weekday: day, hour: hour) }
        }
        var out = HourContent()
        if let value = object["highlight"] {
            let at = "/highlight", highlight = try value.object(at: at)
            try only(["hours", "ranges"], in: highlight, at: at)
            for (index, item) in try (highlight["hours"]?.array(at: at + "/hours") ?? []).enumerated() {
                let pointer = at + "/hours/\(index)"
                out.singles.insert(try slot(item.string(at: pointer), pointer))
            }
            for (index, item) in try (highlight["ranges"]?.array(at: at + "/ranges") ?? []).enumerated() {
                let pointer = at + "/ranges/\(index)", pair = try pair(item, at: pointer)
                let first = try slot(pair.0, pointer + "/0"), last = try slot(pair.1, pointer + "/1")
                guard first.weekday == last.weekday, first.hour <= last.hour else {
                    throw TemporalSpecError("a range of hours is [first, last] within one day, both included", at: pointer)
                }
                for hour in first.hour...last.hour { out.ranged.insert(try civil(at: pointer) { try HourSlot(weekday: first.weekday, hour: hour) }) }
            }
        }
        if let value = object["annotations"] { out.marks = try marks(value, unit: "an hour", key: slot) }
        if let value = object["content"] { out.lines = try lines(value, limit: weekly ? 1 : 2, of: "an hour", key: slot) }
        return out
    }

    private static func pair(_ value: JSONValue, at pointer: String) throws(TemporalSpecError) -> (String, String) {
        let pair = try value.array(at: pointer)
        guard pair.count == 2 else { throw TemporalSpecError("a range is [first, last]", at: pointer) }
        return (try pair[0].string(at: pointer + "/0"), try pair[1].string(at: pointer + "/1"))
    }

    // MARK: Entries

    private static func index(in days: [CivilDate]) -> (JSONValue, String) throws(TemporalSpecError) -> Int {
        { value, pointer throws(TemporalSpecError) in
            guard let index = days.firstIndex(of: try day(value.string(at: pointer), at: pointer)) else {
                throw TemporalSpecError("the day lies outside the period", at: pointer)
            }
            return index
        }
    }

    /// - Parameter column: reads `day`; nil for figures of one day, whose entries name none.
    private static func entries(_ object: [String: JSONValue], column: ((JSONValue, String) throws(TemporalSpecError) -> Int)?,
                                allDay: Bool = false) throws(TemporalSpecError) -> [TimedEntry] {
        guard let list = object["entries"] else { return [] }
        var out: [TimedEntry] = []
        for (index, item) in try list.array(at: "/entries").enumerated() {
            let at = "/entries/\(index)", entry = try item.object(at: at)
            try only(Set(["start", "end", "title", "note", "tone"] + (column == nil ? [] : ["day"])), in: entry, at: at)
            var place = 0
            if let column { place = try column(entry.required("day", at: at), at + "/day") }
            var minutes: Range<Int>?
            if !allDay || entry["start"] != nil || entry["end"] != nil {
                let start = try minute(entry.required("start", at: at), at: at + "/start"), end = try minute(entry.required("end", at: at), at: at + "/end")
                // An entry through midnight has to be supplied as two, one for each day.
                guard start < end else { throw TemporalSpecError("an entry ends after it starts, on the same day", at: at + "/end") }
                minutes = start..<end
            }
            let title = try line(entry.required("title", at: at), at: at + "/title"), note = try optionalLine(entry["note"], at: at + "/note")
            let tone = try tone(entry["tone"], at: at + "/tone")
            out.append(try civil(at: at) { try TimedEntry(column: place, minutes: minutes, title: title, note: note, tone: tone) })
        }
        return out
    }

    /// The supplied window, or whole hours around the entries, or the whole day.
    private static func window(_ object: [String: JSONValue], _ entries: [TimedEntry]) throws(TemporalSpecError) -> Range<Int> {
        let times = entries.compactMap(\.minutes)
        guard let value = object["hours"] else {
            guard let first = times.map(\.lowerBound).min(), let last = times.map(\.upperBound).max() else { return 0..<1440 }
            return first / 60 * 60..<(last + 59) / 60 * 60
        }
        let pair = try value.array(at: "/hours")
        guard pair.count == 2 else { throw TemporalSpecError("hours are [first, last] such as [\"08:00\", \"18:00\"]", at: "/hours") }
        let first = try minute(pair[0], at: "/hours/0"), last = try minute(pair[1], at: "/hours/1")
        guard last - first >= 60 else { throw TemporalSpecError("hours span at least one hour", at: "/hours") }
        if let index = entries.firstIndex(where: { ($0.minutes?.lowerBound ?? first) < first || ($0.minutes?.upperBound ?? last) > last }) {
            throw TemporalSpecError("the entry lies outside hours", at: "/entries/\(index)")
        }
        return first..<last
    }

    // MARK: Tracks

    /// `tracks` name the columns, `events` point at them. Days, times and signs are supplied, never computed.
    private static func tracks(_ object: [String: JSONValue], _ period: String, contains: (CivilDate) -> Bool) throws(TemporalSpecError) -> EventTracks {
        var ids: [String] = [], names: [String] = [], events: [TrackEvent] = []
        for (index, item) in try object.required("tracks", at: "").array(at: "/tracks").enumerated() {
            let at = "/tracks/\(index)", track = try item.object(at: at)
            try only(["id", "label"], in: track, at: at)
            let id = try line(track.required("id", at: at), at: at + "/id")
            guard !ids.contains(id) else { throw TemporalSpecError("a track is listed twice", at: at + "/id") }
            ids.append(id)
            names.append(try line(track.required("label", at: at), at: at + "/label"))
        }
        guard (1...6).contains(ids.count) else { throw TemporalSpecError("the figure has 1 to 6 tracks", at: "/tracks") }
        for (index, item) in try object.required("events", at: "").array(at: "/events").enumerated() {
            let at = "/events/\(index)", event = try item.object(at: at)
            try only(["day", "track", "label", "time", "sign"], in: event, at: at)
            let day = try day(event.required("day", at: at).string(at: at + "/day"), at: at + "/day")
            guard contains(day) else { throw TemporalSpecError("the day lies outside \(period)", at: at + "/day") }
            guard let track = ids.firstIndex(of: try event.required("track", at: at).string(at: at + "/track")) else {
                throw TemporalSpecError("tracks has no such id", at: at + "/track")
            }
            var sign: AstronomicalSign?
            if let value = event["sign"] {
                sign = AstronomicalSign(rawValue: try value.string(at: at + "/sign"))
                guard sign != nil else {
                    throw TemporalSpecError("unknown sign; expected one of " + AstronomicalSign.allCases.map(\.rawValue).joined(separator: ", "), at: at + "/sign")
                }
            }
            let label = try line(event.required("label", at: at), at: at + "/label"), time = try optionalLine(event["time"], at: at + "/time")
            events.append(try civil(at: at) { try TrackEvent(day: day, track: track, label: label, time: time, sign: sign) })
        }
        let note = try optionalLine(object["note"], at: "/note")
        return try civil(at: "/tracks") { try EventTracks(names: names, events: events, note: note) }
    }

    // MARK: Times

    /// `HH:mm` in minutes from midnight. `24:00` is the end of the day.
    private static func minute(_ value: JSONValue, at pointer: String) throws(TemporalSpecError) -> Int {
        let parts = try value.string(at: pointer).split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2, let hour = integer(parts[0], digits: 2), let minute = integer(parts[1], digits: 2),
              minute < 60, hour * 60 + minute <= 1440 else {
            throw TemporalSpecError("expected a time such as 09:30", at: pointer)
        }
        return hour * 60 + minute
    }

    /// `HH`, `HH:mm`, `HH:mm:ss` or with 3, 6 or 9 further digits. The precision is drawn as supplied.
    private static func time(_ value: JSONValue, at pointer: String) throws(TemporalSpecError) -> CivilTime {
        let failure = TemporalSpecError("expected a time such as 09, 09:41, 09:41:30 or 09:41:30.250", at: pointer)
        let parts = try value.string(at: pointer).split(separator: ":", omittingEmptySubsequences: false)
        guard (1...3).contains(parts.count), let hour = integer(parts[0], digits: 2) else { throw failure }
        do {
            if parts.count == 1 { return try CivilTime(hour: hour) }
            guard let minute = integer(parts[1], digits: 2) else { throw failure }
            if parts.count == 2 { return try CivilTime(hour: hour, minute: minute) }
            let last = parts[2].split(separator: ".", omittingEmptySubsequences: false)
            guard (1...2).contains(last.count), let second = integer(last[0], digits: 2) else { throw failure }
            if last.count == 1 { return try CivilTime(hour: hour, minute: minute, second: second) }
            guard let fraction = integer(last[1], digits: last[1].utf8.count) else { throw failure }
            switch last[1].utf8.count {
            case 3: return try CivilTime(hour: hour, minute: minute, second: second, millisecond: fraction)
            case 6: return try CivilTime(hour: hour, minute: minute, second: second, microsecond: fraction)
            case 9: return try CivilTime(hour: hour, minute: minute, second: second, nanosecond: fraction)
            default: throw failure
            }
        } catch { throw failure }
    }

    private static func dialSpans(_ value: JSONValue?) throws(TemporalSpecError) -> [DialSpan] {
        guard let value else { return [] }
        var out: [DialSpan] = [], taken: [Range<Int>] = []
        for (index, item) in try value.array(at: "/spans").enumerated() {
            let at = "/spans/\(index)", span = try item.object(at: at)
            try only(["start", "end", "label", "tone"], in: span, at: at)
            let start = try minute(span.required("start", at: at), at: at + "/start"), end = try minute(span.required("end", at: at), at: at + "/end")
            let label = try optionalLine(span["label"], at: at + "/label"), tone = try tone(span["tone"], at: at + "/tone")
            guard start < 1440, start != end else { throw TemporalSpecError("a span has a start before 24:00 and another end", at: at) }
            let pieces = end > start ? [start..<end] : [start..<1440, 0..<end]
            guard !pieces.contains(where: { piece in taken.contains { $0.overlaps(piece) } }) else {
                throw TemporalSpecError("spans of the dial do not overlap", at: at)
            }
            taken += pieces
            out.append(try civil(at: at) { try DialSpan(start: start, end: end, label: label, tone: tone) })
        }
        guard out.count <= 12 else { throw TemporalSpecError("a dial carries up to 12 spans", at: "/spans") }
        return out
    }

    private static func dialMarks(_ value: JSONValue?) throws(TemporalSpecError) -> [DialMark] {
        guard let value else { return [] }
        var out: [DialMark] = []
        for (index, item) in try value.array(at: "/marks").enumerated() {
            let at = "/marks/\(index)", entry = try item.object(at: at)
            try only(["time", "label", "tone"], in: entry, at: at)
            let time = try minute(entry.required("time", at: at), at: at + "/time")
            guard time < 1440 else { throw TemporalSpecError("a mark stands before 24:00", at: at + "/time") }
            let label = try optionalLine(entry["label"], at: at + "/label"), tone = try tone(entry["tone"], at: at + "/tone")
            out.append(try civil(at: at) { try DialMark(minute: time, label: label, mark: tone) })
        }
        guard out.count <= 12 else { throw TemporalSpecError("a dial carries up to 12 marks", at: "/marks") }
        return out
    }

    private static func tone(_ value: JSONValue?, at pointer: String) throws(TemporalSpecError) -> AnnotationMark {
        if let value { try mark(value, at: pointer) } else { .accent }
    }
    private static func optionalLine(_ value: JSONValue?, at pointer: String) throws(TemporalSpecError) -> String? {
        if let value { try line(value, at: pointer) } else { nil }
    }
}
