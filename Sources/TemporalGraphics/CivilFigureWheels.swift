import Foundation
import TemporalCore
import TemporalFoundation

/// Calendar wheels and clocks. Everything turns clockwise from the top.
extension Canvas {
    private var hairGap: Double { f.stroke.strong }

    private func wheel(_ area: Rect, labels: Double) throws -> (center: Point, radius: Double) {
        let radius = min(area.width / 2 - labels * 1.4, area.height / 2 - labels)
        guard radius >= 90 else { throw GraphicsError.invalidViewport }
        return (Point(x: area.x + area.width / 2, y: area.y + area.height / 2), radius)
    }
    /// Text beside a ring: its box touches the circle but does not cross it.
    private mutating func around(_ value: String, _ p: Point, _ radius: Double, _ degrees: Double, role: ComponentRole, size: Double, color: String, anchor: CivilDate? = nil) throws {
        let m = try c.measured(value, size: size, color: color, display: false).metrics, a = degrees * .pi / 180
        let reach = radius + abs(sin(a)) * m.width / 2 + abs(cos(a)) * (m.ascent + m.descent) / 2
        try text(value, at: Self.around(p, reach, degrees), role: role, anchor: anchor, size: size, color: color)
    }
    /// A sector with a thin gap to its neighbours that has the same width at every radius.
    private mutating func piece(_ p: Point, _ inner: Double, _ outer: Double, _ from: Double, _ to: Double, fill: String, anchor: CivilDate? = nil, spoken: String? = nil, role: ComponentRole = .periodSector) {
        let trim = min((to - from) / 4, hairGap / 2 / ((inner + outer) / 2) * 180 / .pi)
        sector(p, inner: inner, outer: outer, from: from + trim, to: to - trim, fill: fill, role: role, anchor: anchor, spoken: spoken)
    }

    // MARK: Week

    mutating func weekWheel(_ reference: WeekReference, _ content: PeriodContent) throws {
        let week = try week(reference), dates = week.days.compactMap(\.date)
        let ranged = try ranged(content, in: dates)
        let area = try heading(week.title, subtitle: week.subtitle)
        let (p, r) = try wheel(area, labels: 2 * f.type.body), inner = r * 0.62, step = 360.0 / 7
        for (i, day) in week.days.enumerated() {
            let from = Double(i) * step, to = from + step, middle = from + step / 2, date = day.date, spoken = try name(day, form: .wide)
            let chosen = date.map(content.singles.contains) ?? false, member = date.map(ranged.contains) ?? false
            piece(p, inner, r, from, to, fill: chosen ? theme.accent : member ? theme.accentSoft : muted.contains(day.weekday) ? theme.rule : theme.missing, anchor: date, spoken: spoken,
                  role: chosen ? .highlightSingle : member ? .highlightRange : .periodSector)
            if member, !chosen { piece(p, r - 4, r, from, to, fill: theme.accent, anchor: date, role: .highlightRange) }
            try around(try name(day), p, r + f.space.sm, middle, role: .weekdayLabel, size: f.type.body, color: muted.contains(day.weekday) ? theme.muted : theme.ink, anchor: date)
            if let date { try marks(content.marks[date] ?? [], at: Self.around(p, (inner + r) / 2, middle), room: (r - inner), radius: 6, anchor: date) }
        }
        if case let .isoWeek(value) = reference, case let .week(_, w) = value.granule {
            try text("W" + Self.two(w), at: p, role: .weekIdentity, anchor: value, size: f.type.title, color: theme.ink, display: true)
        }
    }

    // MARK: Year

    /// First and last day index of every month, the index counts from zero.
    private func months(_ year: Int) throws -> [(month: CivilDate, first: Int, count: Int)] {
        var first = 0
        return try (1...12).map { m in
            let month = try CivilDate(calendarSystem: .gregorianISO, granule: .month(year: year, month: m)), count = try bridge.days(in: month).count
            defer { first += count }
            return (month, first, count)
        }
    }

    /// Days of highlights and marks on their own ring, so the month sectors keep their colours.
    private mutating func dayRing(_ p: Point, _ inner: Double, _ outer: Double, _ content: PeriodContent, angle: (Int) -> Double, days: [CivilDate]) throws {
        let ranged = try ranged(content, in: days)
        // One continuous track; a day is too narrow for a gap of its own.
        sector(p, inner: inner, outer: outer, from: 0, to: 360, fill: theme.missing, role: .cellSurface)
        var i = 0
        while i < days.count {
            guard ranged.contains(days[i]) else { i += 1; continue }
            let start = i
            while i < days.count, ranged.contains(days[i]) { i += 1 }
            sector(p, inner: inner, outer: outer, from: angle(start), to: angle(i), fill: theme.secondary, role: .highlightRange, anchor: days[start])
        }
        for (i, day) in days.enumerated() where content.singles.contains(day) {
            sector(p, inner: inner, outer: outer, from: angle(i), to: angle(i + 1), fill: theme.accent, role: .highlightSingle, anchor: day)
        }
        // Marks stand inside the ring, one behind the other. Those of near days would cover each other.
        let radius = f.space.xs, track = inner - 2 * f.space.xs
        var last: Double?
        for (i, day) in days.enumerated() {
            guard let all = content.marks[day], !all.isEmpty else { continue }
            let turn = (angle(i) + angle(i + 1)) / 2
            if let last, (turn - last) * .pi / 180 * track < 2.2 * radius { throw GraphicsError.annotationOverflow }
            last = turn
            for (k, item) in all.enumerated() { mark(item, at: Self.around(p, track - Double(k) * 2.5 * radius, turn), radius: radius, anchor: day) }
        }
    }

    mutating func yearWheel(_ year: Int, equalMonths: Bool, _ content: PeriodContent) throws {
        let months = try months(year), total = Double(months.reduce(0) { $0 + $1.count })
        let days = try months.flatMap { try bridge.days(in: $0.month) }
        func angle(_ day: Int) -> Double {
            guard equalMonths else { return Double(day) / total * 360 }
            guard let i = months.lastIndex(where: { $0.first <= day }), day < Int(total) else { return 360 }
            return (Double(i) + Double(day - months[i].first) / Double(months[i].count)) * 30
        }
        let area = try heading("\(year)")
        let (p, r) = try wheel(area, labels: 2 * f.type.body), inner = r * 0.76
        for (i, entry) in months.enumerated() {
            let from = angle(entry.first), to = i == 11 ? 360 : angle(months[i + 1].first)
            // One of the four season colours per quarter, without a claim about the season of a hemisphere.
            piece(p, inner, r, from, to, fill: theme.season[i / 3], anchor: entry.month, spoken: try bridge.monthName(entry.month))
            try around(try bridge.monthName(entry.month, abbreviated: true), p, r + f.space.sm, (from + to) / 2, role: .dateMonthLabel, size: f.type.body, color: theme.ink, anchor: entry.month)
        }
        try dayRing(p, inner - f.space.xs - 14, inner - f.space.xs, content, angle: angle, days: days)
        try text("\(year)", at: p, role: .periodLabel, size: f.type.title, color: theme.ink, display: true)
    }

    mutating func layeredYear(_ year: Int, _ content: PeriodContent) throws {
        let months = try months(year), days = try months.flatMap { try bridge.days(in: $0.month) }, total = Double(days.count)
        func angle(_ day: Int) -> Double { Double(day) / total * 360 }
        let area = try heading("\(year)")
        let (p, r) = try wheel(area, labels: f.space.xs)
        let gap = hairGap, thick = r * 0.13
        // From outside: quarters, months, ISO weeks, days.
        for q in 0..<4 {
            let from = angle(months[q * 3].first), to = q == 3 ? 360 : angle(months[q * 3 + 3].first), unit = try CivilDate(calendarSystem: .gregorianISO, granule: .quarter(year: year, quarter: q + 1))
            piece(p, r - thick, r, from, to, fill: theme.season[q], anchor: unit)
            // The season colours are close to the paper in light and dark themes alike, so the paper colour reads poorly on them.
            try text(try bridge.quarterLabel(unit), at: Self.around(p, r - thick / 2, (from + to) / 2), role: .periodLabel, anchor: unit, size: f.type.body, color: Self.legible(on: theme.season[q], theme.ink, theme.paper))
        }
        var outer = r - thick - gap
        for (i, entry) in months.enumerated() {
            let from = angle(entry.first), to = i == 11 ? 360 : angle(months[i + 1].first)
            piece(p, outer - thick, outer, from, to, fill: theme.missing, anchor: entry.month)
            try text(try bridge.monthName(entry.month, abbreviated: true), at: Self.around(p, outer - thick / 2, (from + to) / 2), role: .dateMonthLabel, anchor: entry.month, size: f.type.weekday, color: theme.ink)
        }
        outer -= thick + gap
        // Weeks at both ends of the year are cut there and keep their own number.
        var start = 0
        let band = thick * 0.8, middle = outer - band / 2
        guard 2 * .pi * middle / 53 >= 1.3 * f.type.minimum else { throw GraphicsError.invalidViewport }
        while start < days.count {
            let week = try bridge.isoWeek(of: days[start])
            guard case let .week(_, w) = week.granule else { throw GraphicsError.invalidAnchor }
            var end = start + 1
            while end < days.count, try bridge.weekday(of: days[end]) != .monday { end += 1 }
            piece(p, outer - band, outer, angle(start), angle(end), fill: w % 2 == 0 ? theme.rule : theme.missing, anchor: week)
            // A cut week has room for its number from four days on.
            if end - start >= 4 {
                try text("\(w)", at: Self.around(p, middle, (angle(start) + angle(end)) / 2), role: .weekIdentity, anchor: week, size: f.type.minimum, color: w % 2 == 0 ? Self.legible(on: theme.rule, theme.ink, theme.paper) : theme.muted)
            }
            start = end
        }
        outer -= band + gap
        try dayRing(p, outer - 14, outer, content, angle: angle, days: days)
        try text("\(year)", at: p, role: .periodLabel, size: f.type.title, color: theme.ink, display: true)
    }

    /// Whichever of two colours has more contrast on a fill, by relative luminance.
    static func legible(on fill: String, _ a: String, _ b: String) -> String {
        func luminance(_ hex: String) -> Double {
            let value = Int(hex.dropFirst(), radix: 16) ?? 0
            return zip([16, 8, 0], [0.2126, 0.7152, 0.0722]).reduce(0) { sum, part in
                let v = Double(value >> part.0 & 255) / 255
                return sum + part.1 * (v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4))
            }
        }
        func contrast(_ x: String) -> Double { let (p, q) = (luminance(x), luminance(fill)); return (max(p, q) + 0.05) / (min(p, q) + 0.05) }
        return contrast(a) >= contrast(b) ? a : b
    }

    // MARK: Day dial

    mutating func dayCycle(_ spans: [DialSpan], _ marks: [DialMark]) throws {
        guard spans.isEmpty || marks.isEmpty, spans.count + marks.count <= 12 else { throw GraphicsError.unsupportedMode }
        let area = try heading("00:00–24:00")
        // The list beside the dial says the times that the dial can only show roughly.
        let rows: [(tone: AnnotationMark, time: String, label: String?)] = spans.map { ($0.tone, Self.clock($0.start) + "–" + Self.clock($0.end), $0.label) }
            + marks.sorted { ($0.minute, $0.mark.rawValue, $0.label ?? "") < ($1.minute, $1.mark.rawValue, $1.label ?? "") }.map { ($0.mark, Self.clock($0.minute), $0.label) }
        let list = rows.isEmpty ? 0 : min(260, area.width * 0.36)
        let (p, r) = try wheel(Rect(x: area.x, y: area.y, width: area.width - list, height: area.height), labels: 2 * f.type.body), inner = r * 0.78
        sector(p, inner: inner, outer: r, from: 0, to: 360, fill: theme.missing, role: .clockFace)
        var taken: [Range<Int>] = []
        for span in spans {
            let pieces = span.end > span.start ? [span.start..<span.end] : [span.start..<1440, 0..<span.end].filter { !$0.isEmpty }
            guard !pieces.contains(where: { a in taken.contains { a.overlaps($0) } }) else { throw GraphicsError.annotationOverflow }
            taken += pieces
            let from = Double(span.start) / 4, spoken = [Self.clock(span.start) + "–" + Self.clock(span.end), span.label].compactMap { $0 }.joined(separator: ", ")
            piece(p, inner, r, from, from + Double(span.length) / 4, fill: color(span.tone), spoken: spoken, role: .highlightRange)
        }
        for hour in 0..<24 {
            let long = hour % 3 == 0, turn = Double(hour) * 15
            bar(Self.around(p, inner - f.space.xs, turn), Self.around(p, inner - (long ? 12 : 8), turn), width: long ? f.stroke.strong : f.stroke.normal, fill: theme.muted, role: .clockTick)
            if long { try around(Self.two(hour), p, r + f.space.sm, turn, role: .hourLabel, size: f.type.body, color: theme.ink) }
        }
        var before: Int?
        for item in marks.sorted(by: { $0.minute < $1.minute }) {
            if let before, Double(item.minute - before) / 4 * .pi / 180 * r < 14 { throw GraphicsError.annotationOverflow }
            before = item.minute
            mark(item.mark, at: Self.around(p, (inner + r) / 2, Double(item.minute) / 4), radius: 6, spoken: [Self.clock(item.minute), item.label].compactMap { $0 }.joined(separator: ", "))
        }
        let height = lineHeight(f.type.body) + (rows.contains { $0.label != nil } ? lineHeight(f.type.weekday) : 0) + f.space.sm
        guard Double(rows.count) * height <= area.height else { throw GraphicsError.invalidViewport }
        var y = p.y - Double(rows.count) * height / 2
        let x = area.x + area.width - list
        for row in rows {
            if marks.isEmpty { rule(x, y + 4, 4, height - f.space.sm - 4, role: .highlightRange, color: color(row.tone)) } else { mark(row.tone, at: Point(x: x + 6, y: y + lineHeight(f.type.body) / 2), radius: 6) }
            let left = x + 20, width = list - 20
            try text(row.time, in: Rect(x: left, y: y, width: width, height: lineHeight(f.type.body)), role: .hourLabel, size: f.type.body, color: theme.ink, display: true)
            if let label = row.label { try text(label, in: Rect(x: left, y: y + lineHeight(f.type.body), width: width, height: lineHeight(f.type.weekday)), role: .contentBody, size: f.type.weekday, color: theme.muted) }
            y += height
        }
    }

    // MARK: Clocks

    /// The time to the supplied precision, never further.
    static func reading(_ t: CivilTime) -> String {
        var out = two(t.hour)
        if let m = t.minute { out += ":" + two(m) }
        if let s = t.second { out += ":" + two(s) }
        if let sub = t.subsecond {
            let digits = switch t.precision { case .millisecond: 3; case .microsecond: 6; default: 9 }
            out += "." + String(repeating: "0", count: max(0, digits - "\(sub)".count)) + "\(sub)"
        }
        return out
    }

    private mutating func face(_ p: Point, _ r: Double, _ time: CivilTime) throws {
        disc(p, r, fill: theme.rule, role: .clockFace)
        disc(p, r - f.stroke.normal, fill: theme.paper, role: .clockFace)
        let numbers = max(f.type.minimum, min(f.type.period, r * 0.13))
        for minute in 0..<60 {
            let hour = minute % 5 == 0, turn = Double(minute) * 6
            // Small dials keep the twelve ticks that can still be told apart.
            guard hour || r >= 80 else { continue }
            bar(Self.around(p, r - 4, turn), Self.around(p, r - (hour ? 4 + r * 0.07 : 4 + r * 0.03), turn), width: hour ? f.stroke.strong : f.stroke.hairline, fill: hour ? theme.ink : theme.muted, role: .clockTick)
        }
        for hour in 1...12 { try text("\(hour)", at: Self.around(p, r - 6 - r * 0.07 - numbers * 0.8, Double(hour) * 30), role: .hourLabel, size: numbers, color: theme.ink, display: true) }
        let spoken = Self.reading(time)
        guard let minute = time.minute else {
            // An hour without minutes is a stretch of the dial. A hand would claim a moment.
            sector(p, inner: r * 0.2, outer: r * 0.62, from: Double(time.hour % 12) * 30, to: Double(time.hour % 12) * 30 + 30, fill: theme.accent, role: .clockHand, spoken: spoken)
            disc(p, 3, fill: theme.ink, role: .clockHand)
            return
        }
        let seconds = Double(time.second ?? 0), m = Double(minute) + seconds / 60, h = Double(time.hour % 12) + m / 60
        bar(p, Self.around(p, r * 0.5, h * 30), width: max(3, r * 0.035), fill: theme.ink, role: .clockHand, spoken: spoken)
        bar(p, Self.around(p, r * 0.7, m * 6), width: max(2, r * 0.02), fill: theme.accent, role: .clockHand)
        if time.second != nil { bar(Self.around(p, -r * 0.14, seconds * 6), Self.around(p, r * 0.8, seconds * 6), width: f.stroke.normal, fill: theme.warm, role: .clockHand) }
        disc(p, max(3, r * 0.03), fill: theme.ink, role: .clockHand)
    }

    /// The whole page, or the part below a supplied title.
    private mutating func page(_ reading: String) throws -> Rect {
        sceneTitle = reading
        guard title != nil else {
            let m = f.layout.margin
            guard size.width > 2 * m, size.height > 2 * m else { throw GraphicsError.invalidViewport }
            return Rect(x: m, y: m, width: size.width - 2 * m, height: size.height - 2 * m)
        }
        return try heading("", bare: true)
    }
    private mutating func heading(_ own: String, bare: Bool) throws -> Rect {
        let margin = f.layout.margin, height = lineHeight(f.type.title), text = title ?? own
        sceneTitle = text
        try self.text(text, in: Rect(x: margin, y: margin, width: size.width - 2 * margin, height: height), role: .periodTitle, size: f.type.title, color: theme.ink, display: true)
        let top = margin + height + f.space.md
        guard size.height - margin > top else { throw GraphicsError.invalidViewport }
        return Rect(x: margin, y: top, width: size.width - 2 * margin, height: size.height - margin - top)
    }

    mutating func analogClock(_ time: CivilTime) throws {
        // A dial of twelve hours leaves the half of the day open, so the reading stands below it.
        let area = try page(Self.reading(time)), line = lineHeight(f.type.period), r = min(area.width / 2, (area.height - line - f.space.md) / 2)
        guard r >= 60 else { throw GraphicsError.invalidViewport }
        let p = Point(x: area.x + area.width / 2, y: area.y + r + (area.height - 2 * r - line - f.space.md) / 2)
        try face(p, r, time)
        try text(Self.reading(time), in: Rect(x: area.x, y: p.y + r + f.space.md, width: area.width, height: line), role: .clockReading, size: f.type.period, color: theme.muted, align: .center)
    }

    mutating func digitalClock(_ time: CivilTime) throws {
        let reading = Self.reading(time), area = try page(reading)
        let probe = try c.measured(reading, size: 100, color: theme.ink, display: true).metrics
        let size = min(1000, 100 * min(area.width / probe.width, area.height / (probe.ascent + probe.descent)) * 0.98)
        try text(reading, in: area, role: .clockReading, size: size, color: theme.ink, display: true, align: .center)
    }

    mutating func worldClock(_ places: [PlaceTime]) throws {
        guard (1...12).contains(places.count) else { throw GraphicsError.invalidViewport }
        let area = try page(places.map { $0.place + " " + Self.reading($0.time) }.joined(separator: ", "))
        let columns = min(4, places.count == 5 || places.count == 6 ? 3 : places.count), rows = (places.count + columns - 1) / columns
        let gap = f.space.lg, w = (area.width - Double(columns - 1) * gap) / Double(columns), h = (area.height - Double(rows - 1) * gap) / Double(rows)
        let name = lineHeight(f.type.day), line = lineHeight(f.type.body), words = name + line + (places.contains { $0.note != nil } ? line : 0)
        let r = min(w / 2, (h - words - f.space.sm) / 2)
        guard r >= 50 else { throw GraphicsError.invalidViewport }
        for (i, place) in places.enumerated() {
            let x = area.x + Double(i % columns) * (w + gap), top = area.y + Double(i / columns) * (h + gap) + (h - words - f.space.sm - 2 * r) / 2
            try face(Point(x: x + w / 2, y: top + r), r, place.time)
            var y = top + 2 * r + f.space.sm
            try text(place.place, in: Rect(x: x, y: y, width: w, height: name), role: .periodLabel, size: f.type.day, color: theme.ink, display: true, align: .center)
            y += name
            try text(Self.reading(place.time), in: Rect(x: x, y: y, width: w, height: line), role: .clockReading, size: f.type.body, color: theme.muted, align: .center)
            y += line
            if let note = place.note { try text(note, in: Rect(x: x, y: y, width: w, height: line), role: .contentBody, size: f.type.weekday, color: theme.muted, align: .center) }
        }
    }
}
