import TemporalCore
import TemporalDesign
import TemporalFoundation

/// The sign of a supplied event. The four principal phases are drawn as discs, the twelve equal zodiac sectors
/// with the pinned symbol face. A constellation has no sign: its label carries the IAU abbreviation.
public enum AstronomicalSign: String, CaseIterable, Sendable {
    case newMoon = "new-moon", firstQuarter = "first-quarter", fullMoon = "full-moon", lastQuarter = "last-quarter"
    case aries, taurus, gemini, cancer, leo, virgo, libra, scorpio, sagittarius, capricorn, aquarius, pisces

    /// Whether the left and the right half of the disc are lit, as seen from the northern hemisphere.
    var lit: (left: Bool, right: Bool)? {
        switch self {
        case .newMoon: (false, false)
        case .firstQuarter: (false, true)
        case .fullMoon: (true, true)
        case .lastQuarter: (true, false)
        default: nil
        }
    }
    /// U+2648 to U+2653, the scalars that the symbol face admits.
    var glyph: String? {
        let all: [Self] = [.aries, .taurus, .gemini, .cancer, .leo, .virgo, .libra, .scorpio, .sagittarius, .capricorn, .aquarius, .pisces]
        return all.firstIndex(of: self).flatMap { Unicode.Scalar(0x2648 + UInt32($0)) }.map { String($0) }
    }
}

/// A supplied event on a civil day. Nothing is computed: the day, and the time with its scale, are the source's.
public struct TrackEvent: Sendable {
    public let day: CivilDate
    /// Counts the tracks of the figure from zero.
    public let track: Int
    public let label: String
    public let time: String?
    public let sign: AstronomicalSign?
    public init(day: CivilDate, track: Int, label: String, time: String? = nil, sign: AstronomicalSign? = nil) throws {
        guard track >= 0, case .day = day.granule else { throw TemporalValueError.invalidCoordinate }
        self.day = day; self.track = track; self.label = label; self.time = time; self.sign = sign
    }
}

/// Named tracks with their events. `note` says which source, date policy and time scale the figure follows.
public struct EventTracks: Sendable {
    public let names: [String]
    public let events: [TrackEvent]
    public let note: String?
    public init(names: [String], events: [TrackEvent], note: String? = nil) throws {
        guard !names.isEmpty, events.allSatisfy({ names.indices.contains($0.track) }) else { throw TemporalValueError.invalidCoordinate }
        self.names = names; self.events = events; self.note = note
    }
    /// By day, then by track, then in the supplied order. Events of one day may use different time scales,
    /// so their times say nothing about the order.
    var ordered: [TrackEvent] {
        func key(_ event: TrackEvent) -> (Int, Int, Int) {
            if case let .day(_, m, d) = event.day.granule { (m, d, event.track) } else { (0, 0, event.track) }
        }
        return events.enumerated().sorted { a, b in
            let (x, y) = (key(a.element), key(b.element))
            return x == y ? a.offset < b.offset : x < y
        }.map(\.element)
    }
}

/// Lists of days and of supplied events.
extension Canvas {
    // MARK: Month list

    /// `calendar.month-list`: one row for each day, in two columns where the width admits them. No time axis.
    mutating func monthList(_ month: CivilDate, _ content: PeriodContent) throws {
        let days = try bridge.days(in: month), ranged = try ranged(content, in: days)
        let area = try heading(bridge.monthTitle(month))
        let gap = f.space.xl, columns = area.width >= 2 * 300 + gap ? 2 : 1, rows = columns == 2 ? 16 : 31
        let w = (area.width - Double(columns - 1) * gap) / Double(columns), h = min(area.height / Double(rows), 56)
        let number = 2 * f.type.day, name = 4 * f.type.weekday, radius = f.space.xs + 1, inset = f.space.xs
        guard h >= lineHeight(f.type.weekday), w >= number + name + 8 * f.type.body else { throw GraphicsError.invalidViewport }
        let cells = days.indices.map { Rect(x: area.x + Double($0 / rows) * (w + gap), y: area.y + Double($0 % rows) * h, width: w, height: h) }
        // Neighbours stand below each other, so a range is one band in each column.
        var i = 0
        while i < days.count {
            guard ranged.contains(days[i]) else { i += 1; continue }
            let first = cells[i]
            var last = first
            i += 1
            while i < days.count, ranged.contains(days[i]), cells[i].x == first.x { last = cells[i]; i += 1 }
            elements.append(c.surface(Rect(x: first.x, y: first.y, width: w, height: last.y + h - first.y), role: .highlightRange,
                                      fill: theme.accentSoft, stroke: theme.accent, radius: f.radius.small))
        }
        for (i, day) in days.enumerated() {
            let box = cells[i], label = try bridge.dayLabels(day), quiet = muted.contains(try bridge.weekday(of: day))
            if content.singles.contains(day) { single(box, anchor: day) }
            try text("\(i + 1)", in: Rect(x: box.x + inset, y: box.y, width: number - f.space.sm, height: h), role: .dayNumber, anchor: day,
                     size: f.type.day - 2, color: quiet ? theme.muted : theme.ink, display: true, align: .trailing)
            try text(label.weekdayShort, in: Rect(x: box.x + number + f.space.sm, y: box.y, width: name - f.space.sm, height: h), role: .weekdayLabel,
                     anchor: day, size: f.type.weekday, color: theme.muted)
            let left = box.x + number + name + f.space.sm, room = box.x + w - inset - left
            if let marks = content.marks[day] {
                try self.marks(marks, at: Point(x: left + Double(3 * marks.count - 1) * radius / 2, y: box.y + h / 2), room: room, radius: radius, anchor: day)
            }
            if let supplied = content.lines[day] {
                let size = f.type.weekday, line = size * 1.4
                let lines = try supplied.flatMap { try wrapped($0, width: room, size: size) }
                guard Double(lines.count) * line <= h + 1e-6 else { throw GraphicsError.textDoesNotFit }
                for (k, value) in lines.enumerated() {
                    let y = box.y + h / 2 + (Double(k) - Double(lines.count) / 2) * line
                    try text(value, in: Rect(x: left, y: y, width: room, height: line), role: .contentBody, anchor: day, size: size, color: theme.accentInk)
                }
            }
            // The week ends where the locale ends it.
            let next = try bridge.day(after: day), ends = try bridge.weekday(of: next) == bridge.displayFirstWeekday
            let stroke = ends ? f.stroke.normal : f.stroke.hairline
            rule(box.x, box.y + h - stroke / 2, w, stroke, color: ends ? theme.muted : theme.rule, anchor: day)
        }
    }

    // MARK: Signs

    private func luminance(_ hex: String) -> Int {
        let value = Int(hex.drop { $0 == "#" }, radix: 16) ?? 0
        return (value >> 16 & 255) * 3 + (value >> 8 & 255) * 6 + value & 255
    }
    /// The elements are the same for every phase and theme, only the fills differ. A lit half is always the
    /// lighter colour, so a full moon never looks like a new moon in a dark theme.
    private mutating func sign(_ sign: AstronomicalSign, at p: Point, radius r: Double, anchor: CivilDate?, spoken: String?) throws {
        if let lit = sign.lit {
            let dark = luminance(theme.paper) < luminance(theme.ink), light = dark ? theme.ink : theme.paper, shade = dark ? theme.paper : theme.ink
            elements.append(SceneElement(role: .astroEventGlyph, anchor: anchor, primitive: .circle(x: p.x, y: p.y, radius: r, fill: theme.ink), accessibilityLabel: spoken))
            // The right half lies on a full disc, so no seam shows where both have the same colour.
            let inner = r - f.stroke.normal, half = (0...36).map { Self.around(p, inner, Double($0) * 5) }
            elements.append(SceneElement(role: .astroEventGlyph, anchor: anchor, primitive: .circle(x: p.x, y: p.y, radius: inner, fill: lit.left ? light : shade)))
            elements.append(SceneElement(role: .astroEventGlyph, anchor: anchor, primitive: .polygon(half, fill: lit.right ? light : shade)))
        } else if let glyph = sign.glyph {
            let style = TextStyle(fontFamily: AstroVisualTokens.symbolFontFamily, size: 2 * r, color: theme.ink), m = try c.measurer.measure(glyph, style: style)
            guard [m.width, m.ascent, m.descent, m.leadingOverhang].allSatisfy({ $0.isFinite && $0 >= 0 }) else { throw GraphicsError.textDoesNotFit }
            elements.append(SceneElement(role: .astroEventGlyph, anchor: anchor, primitive: .text(glyph, x: p.x - m.width / 2 + m.leadingOverhang,
                baseline: p.y + (m.ascent - m.descent) / 2, style: style), accessibilityLabel: spoken))
        }
    }

    // MARK: Year by tracks

    /// `astronomy.annual-track-matrix`: months as rows, tracks as columns.
    mutating func trackMatrix(_ year: Int, _ tracks: EventTracks) throws {
        guard tracks.names.count <= 6 else { throw GraphicsError.invalidViewport }
        var months: [[[TrackEvent]]] = Array(repeating: Array(repeating: [], count: tracks.names.count), count: 12)
        for event in tracks.ordered {
            guard case let .day(y, m, _) = event.day.granule, y == year else { throw GraphicsError.invalidAnchor }
            months[m - 1][event.track].append(event)
        }
        var area = refined ? try refinedHeading("\(year)", right: tracks.note) : try heading("\(year)", subtitle: tracks.note)
        let head = lineHeight(f.type.weekday) + f.space.sm, label = 5 * f.type.weekday, gap = f.space.md, r = 9.0
        let size = f.type.weekday, line = max(2 * r, size * 1.4) + 2, slot = 2 * r + f.space.sm
        func number(_ event: TrackEvent) -> String { if case let .day(_, _, d) = event.day.granule { "\(d)" } else { "" } }

        // A track with a sign on every event and three or more of them in some month shows signs and day numbers
        // only. A key below the figure then holds the labels.
        let short = tracks.names.indices.map { t in
            months.contains { $0[t].count > 2 } && months.allSatisfy { $0[t].allSatisfy { $0.sign != nil } }
        }
        var key: [(sign: AstronomicalSign, label: String)] = []
        for event in tracks.ordered where short[event.track] {
            if let sign = event.sign, !key.contains(where: { $0.sign == sign && $0.label == event.label }) { key.append((sign, event.label)) }
        }
        // The order of the signs, not of their first appearance in the year.
        let order = AstronomicalSign.allCases
        key.sort { (order.firstIndex(of: $0.sign) ?? 0, $0.label) < (order.firstIndex(of: $1.sign) ?? 0, $1.label) }
        var keyRows: [[(sign: AstronomicalSign, label: String, x: Double)]] = [], x = 0.0
        for item in key {
            let width = 2 * r + f.space.sm + (try c.measured(item.label, size: size, color: theme.muted, display: false).metrics.width)
            guard width <= area.width else { throw GraphicsError.textDoesNotFit }
            if keyRows.isEmpty || x + width > area.width { keyRows.append([]); x = 0 }
            keyRows[keyRows.count - 1].append((item.sign, item.label, x))
            x += width + f.space.lg
        }
        let foot = keyRows.isEmpty ? 0 : f.space.md + Double(keyRows.count) * line
        area = Rect(x: area.x, y: area.y, width: area.width, height: area.height - foot)

        // Every column takes what its widest cell needs, the rest is shared equally.
        let indent = 2 * size, signed = 2 * r + f.space.sm
        let hasSigns = tracks.names.indices.map { t in months.contains { $0[t].contains { $0.sign != nil } } }
        var widths: [Double] = []
        for (t, name) in tracks.names.enumerated() {
            var need = try c.measured(name, size: size, color: theme.ink, display: false).metrics.width
            if short[t] {
                need = max(need, Double(months.map { $0[t].count }.max() ?? 0) * slot)
            } else {
                for event in months.flatMap({ $0[t] }) {
                    need = max(need, indent + (hasSigns[t] ? signed : 0) + (try c.measured(event.label, size: size, color: theme.ink, display: false).metrics.width))
                }
            }
            widths.append(need + gap)
        }
        let free = area.width - label - widths.reduce(0, +), h = isOpen ? 44 : min((area.height - head) / 12, 64)
        guard free >= -1e-6 else { throw GraphicsError.textDoesNotFit }
        widths = widths.map { $0 + max(0, free) / Double(widths.count) }
        guard h >= line else { throw GraphicsError.invalidViewport }

        var left = [area.x + label]
        for width in widths { left.append(left[left.count - 1] + width) }
        for (t, name) in tracks.names.enumerated() {
            try text(name, in: Rect(x: left[t], y: area.y, width: widths[t] - gap + 1e-6, height: lineHeight(size)), role: .astroTrackHeading, size: size, color: theme.muted)
        }
        rule(area.x, area.y + head - f.stroke.normal, area.width, refined ? f.stroke.hairline : f.stroke.normal, role: .astroTrackRule, color: refined ? nil : theme.muted)
        for m in 0..<12 {
            let y = area.y + head + Double(m) * h, month = try CivilDate(calendarSystem: .gregorianISO, granule: .month(year: year, month: m + 1))
            try text(try bridge.monthName(month, abbreviated: true), in: Rect(x: area.x, y: y, width: label - f.space.xs, height: h), role: .astroMonthLabel, anchor: month, size: f.type.body, color: theme.ink, display: refined)
            for t in tracks.names.indices {
                let events = months[m][t]
                func spoken(_ event: TrackEvent) -> String { ([tracks.names[t], event.label, event.time].compactMap { $0 }).joined(separator: ", ") }
                if short[t] {
                    let below = f.type.caption * 1.4, tall = 2 * r + below
                    guard h >= tall + 2 else { throw GraphicsError.invalidViewport }
                    for (i, event) in events.enumerated() {
                        let x = left[t] - f.space.xs + Double(i) * slot, top = y + (h - tall) / 2
                        if let sign = event.sign { try self.sign(sign, at: Point(x: x + slot / 2, y: top + r), radius: r, anchor: event.day, spoken: spoken(event)) }
                        try text(number(event), in: Rect(x: x, y: top + 2 * r, width: slot, height: below), role: .astroEventDate, anchor: event.day, size: f.type.caption, color: theme.muted, align: .center)
                    }
                } else {
                    guard Double(events.count) * line <= h + 1e-6 else { throw GraphicsError.textDoesNotFit }
                    for (i, event) in events.enumerated() {
                        let top = y + h / 2 + (Double(i) - Double(events.count) / 2) * line
                        try text(number(event), in: Rect(x: left[t], y: top, width: indent - f.space.xs, height: line), role: .astroEventDate, anchor: event.day, size: size, color: theme.muted)
                        var x = left[t] + indent
                        if hasSigns[t] {
                            if let sign = event.sign { try self.sign(sign, at: Point(x: x + r, y: top + line / 2), radius: r, anchor: event.day, spoken: spoken(event)) }
                            x += signed
                        }
                        try text(event.label, in: Rect(x: x, y: top, width: left[t] + widths[t] - x, height: line), role: .astroEventLabel, anchor: event.day, size: size, color: theme.ink, spoken: spoken(event))
                    }
                }
            }
            if !refined || m < 11 { rule(area.x, y + h - f.stroke.hairline, area.width, f.stroke.hairline, role: .astroTrackRule) }
        }
        ends(at: area.y + head + 12 * h + foot)
        let top = area.y + head + 12 * h + f.space.md
        for (row, items) in keyRows.enumerated() {
            for item in items {
                let y = top + Double(row) * line, x = area.x + item.x
                try sign(item.sign, at: Point(x: x + r, y: y + line / 2), radius: r, anchor: nil, spoken: nil)
                try text(item.label, in: Rect(x: x + signed, y: y, width: area.x + area.width - x - signed + 1e-6, height: line), role: .astroLegend, size: size, color: theme.muted)
            }
        }
    }

    // MARK: Month by events

    /// `astronomy.month-event-agenda`: one row for each event, with its track and the time as the source reports it.
    mutating func eventAgenda(_ month: CivilDate, _ tracks: EventTracks) throws {
        guard case let .month(y, m) = month.granule, !tracks.events.isEmpty, tracks.events.allSatisfy({
            if case let .day(year, number, _) = $0.day.granule { year == y && number == m } else { false }
        }) else { throw GraphicsError.invalidAnchor }
        let events = tracks.ordered
        let area = refined ? try refinedHeading(bridge.monthTitle(month), right: tracks.note) : try heading(bridge.monthTitle(month), subtitle: tracks.note)
        let h = isOpen ? 52 : min(area.height / Double(events.count), 64), r = 12.0, date = 4 * f.type.period, gap = f.space.md
        let signs = events.contains { $0.sign != nil } ? 2 * r + gap : 0
        let title = lineHeight(f.type.body), below = lineHeight(f.type.caption)
        var times = 0.0
        for event in events { if let time = event.time { times = max(times, try c.measured(time, size: f.type.weekday, color: theme.muted, display: false).metrics.width) } }
        let left = area.x + date + signs, right = area.x + area.width - (times > 0 ? times + gap : 0)
        guard h >= title + below + f.space.xs, right - left >= 8 * f.type.body else { throw GraphicsError.invalidViewport }
        if !refined { rule(area.x, area.y - f.stroke.normal / 2, area.width, f.stroke.normal, role: .astroTrackRule, color: theme.muted) }
        for (i, event) in events.enumerated() {
            let y = area.y + Double(i) * h, labels = try bridge.dayLabels(event.day), track = tracks.names[event.track]
            let starts = i == 0 || events[i - 1].day != event.day, ends = i == events.count - 1 || events[i + 1].day != event.day
            // The date stands once, at the first event of its day.
            if starts {
                try text(labels.number.trimmingPunctuation, in: Rect(x: area.x, y: y, width: 2 * f.type.period - f.space.sm, height: h), role: .astroEventDate, anchor: event.day, size: f.type.period, color: theme.ink, display: true, align: .trailing)
                try text(labels.weekdayShort, in: Rect(x: area.x + 2 * f.type.period, y: y, width: date - 2 * f.type.period, height: h), role: .astroEventDate, anchor: event.day, size: f.type.weekday, color: theme.muted)
            }
            if let sign = event.sign { try self.sign(sign, at: Point(x: area.x + date + r, y: y + h / 2), radius: r, anchor: event.day, spoken: event.label) }
            let top = y + (h - title - below) / 2, width = right - left
            try text(event.label, in: Rect(x: left, y: top, width: width, height: title), role: .astroEventLabel, anchor: event.day, size: f.type.body, color: theme.ink)
            try text(track, in: Rect(x: left, y: top + title, width: width, height: below), role: .astroLegend, anchor: event.day, size: f.type.caption, color: theme.muted)
            if let time = event.time {
                try text(time, in: Rect(x: right, y: y, width: times + gap, height: h), role: .astroSourceTime, anchor: event.day, size: f.type.weekday, color: theme.muted, align: .trailing)
            }
            // Events of one day belong together, so only a new day draws the full line.
            let start = ends ? area.x : left
            if !refined || i < events.count - 1 { rule(start, y + h - f.stroke.hairline, area.x + area.width - start, f.stroke.hairline, role: .astroTrackRule) }
        }
        self.ends(at: area.y + Double(events.count) * h)
    }
}

private extension String {
    /// `24` for the German `24.`
    var trimmingPunctuation: String { String(prefix { $0.isNumber }) }
}
