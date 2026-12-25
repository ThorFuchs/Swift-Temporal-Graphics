import Foundation
import TemporalCore
import TemporalFoundation

/// Calendar wheels and clocks in the refined finish.
extension Canvas {
    /// The square for a wheel. The middle of the wheel names the period, so only a supplied title stands above it.
    private mutating func wheelArea(_ own: String) throws -> (center: Point, radius: Double) {
        let area = title == nil ? try rest() : try refinedHeading("")
        if title == nil { sceneTitle = own }
        let r = isOpen ? area.width / 2 : min(area.width, area.height) / 2
        guard r >= 100 else { throw GraphicsError.invalidViewport }
        ends(at: area.y + 2 * r)
        return (Point(x: area.x + area.width / 2, y: isOpen ? area.y + r : area.y + area.height / 2), r)
    }

    // MARK: Week

    mutating func refinedWeekWheel(_ reference: WeekReference, _ content: PeriodContent) throws {
        let week = try week(reference), dates = week.days.compactMap(\.date)
        let ranged = try ranged(content, in: dates), tones = try tones(of: content.ranges, in: dates)
        let (p, r) = try wheelArea(week.title), inner = r * 0.56, step = 360.0 / 7
        for (i, day) in week.days.enumerated() {
            let from = Double(i) * step, to = from + step, date = day.date, chosen = date.map(content.singles.contains) ?? false, member = date.map(ranged.contains) ?? false
            let tone = tones.last { $0.indices.contains(i) }?.tone ?? .accent
            let quiet = theme.tint(theme.ink, muted.contains(day.weekday) ? (theme.isDark ? 0.21 : 0.12) : (theme.isDark ? 0.13 : 0.055))
            piece(p, inner, r, from, to, fill: chosen ? theme.accent : member ? theme.tint(color(tone), 0.3) : quiet, anchor: date, spoken: try name(day, form: .wide),
                  role: chosen ? .highlightSingle : member ? .highlightRange : .periodSector)
            let at = Self.around(p, (inner + r) / 2, from + step / 2), marks = date.flatMap { content.marks[$0] } ?? [], lift = marks.isEmpty ? 0 : 8.0
            let strong = chosen ? theme.onAccent : theme.ink, soft = chosen ? theme.onAccent : theme.muted
            if let date {
                try text(try name((day.weekday, nil)), at: Point(x: at.x, y: at.y - 13 - lift), role: .weekdayLabel, anchor: date, size: Scale.label, color: soft)
                try text("\(try Self.number(date))", at: Point(x: at.x, y: at.y + 6 - lift), role: .dayNumber, anchor: date, size: 21, color: strong, display: true)
                try self.marks(marks, at: Point(x: at.x, y: at.y + 19), room: r - inner, radius: 4.5, anchor: date)
            } else { try text(try name(day), at: at, role: .weekdayLabel, size: 17, color: strong, display: true) }
        }
        if case let .isoWeek(value) = reference {
            try text(try weekName(value), at: Point(x: p.x, y: p.y - 9), role: .weekIdentity, anchor: value, size: Scale.title, color: theme.ink, display: true)
            let below = try c.broken(week.title, width: inner * 1.6, size: Scale.label).lines
            for (i, line) in below.enumerated() { try text(line, at: Point(x: p.x, y: p.y + 16 + Double(i) * 16), role: .periodTitle, size: Scale.label, color: theme.muted) }
        } else if !dates.isEmpty {
            for (i, line) in try c.broken(week.title, width: inner * 1.6, size: Scale.head, display: true).lines.enumerated() {
                try text(line, at: Point(x: p.x, y: p.y + Double(i) * 20 - 10), role: .periodTitle, size: Scale.head, color: theme.ink, display: true)
            }
        }
    }

    // MARK: Year

    /// The ring of the days: ranges as arcs, single days as discs, marks in their own shapes, each at its day.
    private mutating func refinedDayRing(_ p: Point, _ outer: Double, _ thick: Double, _ content: PeriodContent, days: [CivilDate], angle: (Int) -> Double) throws {
        _ = try ranged(content, in: days)
        let inner = outer - thick, middle = outer - thick / 2, r = min(6, thick / 2 - 1.5)
        sector(p, inner: inner, outer: outer, from: 0, to: 360, fill: theme.missing, role: .cellSurface)
        for item in try tones(of: content.ranges, in: days) {
            guard let first = item.indices.first, let last = item.indices.last else { continue }
            sector(p, inner: inner, outer: outer, from: angle(first), to: angle(last + 1), fill: color(item.tone), role: .highlightRange, anchor: days[first])
        }
        var last: Double?
        for (i, day) in days.enumerated() {
            let turn = (angle(i) + angle(i + 1)) / 2
            if content.singles.contains(day) {
                let at = Self.around(p, middle, turn)
                disc(at, r + 1.5, fill: theme.paper, role: .highlightSingle)
                elements.append(SceneElement(role: .highlightSingle, anchor: day, primitive: .circle(x: at.x, y: at.y, radius: r, fill: theme.accent)))
            }
            guard let all = content.marks[day], !all.isEmpty else { continue }
            if let last, (turn - last) * .pi / 180 * middle < 2 * r { throw GraphicsError.annotationOverflow }
            last = turn
            for (k, item) in all.enumerated() { mark(item, at: Self.around(p, middle - Double(k) * 2.4 * r, turn), radius: r, anchor: day) }
        }
    }

    mutating func refinedYearWheel(_ year: Int, equalMonths: Bool, _ content: PeriodContent) throws {
        let months = try months(year), total = Double(months.reduce(0) { $0 + $1.count }), days = try months.flatMap { try bridge.days(in: $0.month) }
        func angle(_ day: Int) -> Double {
            guard equalMonths else { return Double(day) / total * 360 }
            guard let i = months.lastIndex(where: { $0.first <= day }), day < Int(total) else { return 360 }
            return (Double(i) + Double(day - months[i].first) / Double(months[i].count)) * 30
        }
        let (p, r) = try wheelArea("\(year)"), inner = r * 0.7
        for (i, entry) in months.enumerated() {
            let from = angle(entry.first), to = i == 11 ? 360 : angle(months[i + 1].first)
            // One of the four season colours per quarter, without a claim about the season of a hemisphere.
            piece(p, inner, r, from, to, fill: theme.season[i / 3], anchor: entry.month, spoken: try bridge.monthName(entry.month))
            try text(try bridge.monthName(entry.month, abbreviated: true), at: Self.around(p, (inner + r) / 2, (from + to) / 2), role: .dateMonthLabel, anchor: entry.month, size: Scale.head,
                     color: Self.legible(on: theme.season[i / 3], theme.ink, theme.paper), display: true)
        }
        try refinedDayRing(p, inner - 5, 16, content, days: days, angle: angle)
        try text("\(year)", at: p, role: .periodLabel, size: 40, color: theme.ink, display: true)
    }

    mutating func refinedLayeredYear(_ year: Int, _ content: PeriodContent) throws {
        let months = try months(year), days = try months.flatMap { try bridge.days(in: $0.month) }, total = Double(days.count)
        func angle(_ day: Int) -> Double { Double(day) / total * 360 }
        let (p, r) = try wheelArea("\(year)"), gap = 3.0, thick = r * 0.13
        for q in 0..<4 {
            let from = angle(months[q * 3].first), to = q == 3 ? 360 : angle(months[q * 3 + 3].first), unit = try CivilDate(calendarSystem: .gregorianISO, granule: .quarter(year: year, quarter: q + 1))
            piece(p, r - thick, r, from, to, fill: theme.season[q], anchor: unit)
            try text(try bridge.quarterLabel(unit), at: Self.around(p, r - thick / 2, (from + to) / 2), role: .periodLabel, anchor: unit, size: 16,
                     color: Self.legible(on: theme.season[q], theme.ink, theme.paper), display: true)
        }
        var outer = r - thick - gap
        for (i, entry) in months.enumerated() {
            let from = angle(entry.first), to = i == 11 ? 360 : angle(months[i + 1].first)
            piece(p, outer - thick, outer, from, to, fill: theme.tint(theme.season[i / 3], 0.45), anchor: entry.month)
            try text(try bridge.monthName(entry.month, abbreviated: true), at: Self.around(p, outer - thick / 2, (from + to) / 2), role: .dateMonthLabel, anchor: entry.month, size: Scale.body, color: theme.ink)
        }
        outer -= thick + gap
        // Weeks at both ends of the year are cut there and keep their own number.
        var start = 0
        let band = thick * 0.72, middle = outer - band / 2
        guard 2 * .pi * middle / 53 >= 1.3 * f.type.minimum else { throw GraphicsError.invalidViewport }
        while start < days.count {
            let week = try bridge.isoWeek(of: days[start])
            guard case let .week(_, w) = week.granule else { throw GraphicsError.invalidAnchor }
            var end = start + 1
            while end < days.count, try bridge.weekday(of: days[end]) != .monday { end += 1 }
            piece(p, outer - band, outer, angle(start), angle(end), fill: theme.missing, anchor: week)
            if end - start >= 4 { try text("\(w)", at: Self.around(p, middle, (angle(start) + angle(end)) / 2), role: .weekIdentity, anchor: week, size: f.type.minimum, color: theme.muted) }
            start = end
        }
        outer -= band + gap
        try refinedDayRing(p, outer, 16, content, days: days, angle: angle)
        try text("\(year)", at: p, role: .periodLabel, size: 44, color: theme.ink, display: true)
    }

    // MARK: Day dial

    mutating func refinedDayCycle(_ spans: [DialSpan], _ marks: [DialMark]) throws {
        guard spans.isEmpty || marks.isEmpty, spans.count + marks.count <= 12 else { throw GraphicsError.unsupportedMode }
        let rows: [(tone: AnnotationMark, time: String, label: String?)] = spans.map { ($0.tone, Self.clock($0.start) + "–" + Self.clock($0.end), $0.label) }
            + marks.sorted { ($0.minute, $0.mark.rawValue, $0.label ?? "") < ($1.minute, $1.mark.rawValue, $1.label ?? "") }.map { ($0.mark, Self.clock($0.minute), $0.label) }
        let area: Rect
        if title == nil { area = try rest(); sceneTitle = "00:00–24:00" } else { area = try refinedHeading("") }
        let line = Scale.head * 1.35, small = Scale.label * 1.4, entry = line + (rows.contains { $0.label != nil } ? small : 0), space = 14.0
        let needed = Double(rows.count) * (entry + space) - space, list = rows.isEmpty ? 0 : min(210, area.width * 0.36), gap = rows.isEmpty ? 0 : f.space.xl
        let r = isOpen ? min(160, (area.width - list - gap) / 2) : min((area.width - list - gap) / 2, area.height / 2), height = isOpen ? max(2 * r, needed) : area.height
        guard r >= 80, needed <= height else { throw GraphicsError.invalidViewport }
        let p = Point(x: area.x + (area.width - list - gap) / 2, y: area.y + height / 2), inner = r * 0.76
        sector(p, inner: inner, outer: r, from: 0, to: 360, fill: theme.missing, role: .clockFace)
        var taken: [Range<Int>] = []
        for span in spans {
            let pieces = span.end > span.start ? [span.start..<span.end] : [span.start..<1440, 0..<span.end].filter { !$0.isEmpty }
            guard !pieces.contains(where: { a in taken.contains { a.overlaps($0) } }) else { throw GraphicsError.annotationOverflow }
            taken += pieces
            let from = Double(span.start) / 4, spoken = [Self.clock(span.start) + "–" + Self.clock(span.end), span.label].compactMap { $0 }.joined(separator: ", ")
            piece(p, inner, r, from, from + Double(span.length) / 4, fill: color(span.tone), spoken: spoken, role: .highlightRange)
        }
        // Hours inside the ring: a tick for each, a number for every third.
        for hour in 0..<24 {
            let main = hour % 6 == 0, turn = Double(hour) * 15
            bar(Self.around(p, inner - 5, turn), Self.around(p, inner - (hour % 3 == 0 ? 11 : 8), turn), width: hour % 3 == 0 ? f.stroke.normal : f.stroke.hairline, fill: theme.muted, role: .clockTick)
            if hour % 3 == 0 { try text("\(hour)", at: Self.around(p, inner - 23, turn), role: .hourLabel, size: main ? Scale.head : Scale.label, color: main ? theme.ink : theme.muted, display: main) }
        }
        var before: Int?
        for item in marks.sorted(by: { $0.minute < $1.minute }) {
            if let before, Double(item.minute - before) / 4 * .pi / 180 * r < 14 { throw GraphicsError.annotationOverflow }
            before = item.minute
            mark(item.mark, at: Self.around(p, (inner + r) / 2, Double(item.minute) / 4), radius: 7, spoken: [Self.clock(item.minute), item.label].compactMap { $0 }.joined(separator: ", "))
        }
        let x = area.x + area.width - list
        var y = p.y - needed / 2
        for row in rows {
            if marks.isEmpty { elements.append(c.surface(Rect(x: x, y: y + 1, width: 3.5, height: entry - 2), role: .highlightRange, fill: color(row.tone), radius: 1.75)) }
            else { mark(row.tone, at: Point(x: x + 4, y: y + line / 2), radius: 5) }
            // What it is comes first, when it is below.
            let first = try c.broken(row.label ?? row.time, width: list - 16, size: Scale.head, display: true, most: 1)
            try text(first.lines[0], in: Rect(x: x + 16, y: y, width: list - 16, height: line), role: .clockReading, size: Scale.head, color: theme.ink, display: true, spoken: first.cut ? row.label : nil)
            if row.label != nil { try text(row.time, in: Rect(x: x + 16, y: y + line, width: list - 16, height: small), role: .clockReading, size: Scale.label, color: theme.muted) }
            y += entry + space
        }
        ends(at: area.y + height)
    }

    // MARK: Clocks

    /// A dial with round hands. `night` turns paper and ink around, so that places on the other side of the day stand out.
    private mutating func refinedFace(_ p: Point, _ r: Double, _ time: CivilTime, night: Bool) throws {
        let lightInk = theme.isDark ? theme.paper : theme.ink, darkInk = theme.isDark ? theme.ink : theme.paper
        let ground = night ? (theme.isDark ? theme.missing : theme.ink) : (theme.isDark ? theme.ink : theme.missing), ink = night ? darkInk : lightInk
        disc(p, r, fill: ground, role: .clockFace)
        let numbers = max(f.type.minimum, r * 0.16)
        if r >= 80 {
            for minute in 0..<60 where minute % 5 != 0 { bar(Self.around(p, r * 0.95, Double(minute) * 6), Self.around(p, r * 0.91, Double(minute) * 6), width: 1, fill: theme.muted, role: .clockTick) }
        }
        for hour in 0..<12 { bar(Self.around(p, r * 0.95, Double(hour) * 30), Self.around(p, r * 0.88, Double(hour) * 30), width: max(1.2, r * 0.016), fill: ink, role: .clockTick) }
        for hour in 1...12 { try text("\(hour)", at: Self.around(p, r * 0.75, Double(hour) * 30), role: .hourLabel, size: numbers, color: ink, display: true) }
        let spoken = Self.reading(time)
        guard let minute = time.minute else {
            sector(p, inner: r * 0.2, outer: r * 0.56, from: Double(time.hour % 12) * 30, to: Double(time.hour % 12) * 30 + 30, fill: theme.accent, role: .clockHand, spoken: spoken)
            disc(p, 3, fill: ink, role: .clockHand)
            return
        }
        // Hour and minute hand end before the numbers, so that they never cover one.
        func hand(_ length: Double, _ turn: Double, _ width: Double, _ fill: String, tail: Double = 0, spoken: String? = nil) {
            let a = Self.around(p, -tail, turn), b = Self.around(p, length, turn)
            bar(a, b, width: width, fill: fill, role: .clockHand, spoken: spoken)
            for end in [a, b] { disc(end, width / 2, fill: fill, role: .clockHand) }
        }
        let seconds = Double(time.second ?? 0), m = Double(minute) + seconds / 60, h = Double(time.hour % 12) + m / 60
        hand(r * 0.42, h * 30, max(3.5, r * 0.055), ink, spoken: spoken)
        hand(r * 0.63, m * 6, max(3, r * 0.04), ink)
        disc(p, max(3.5, r * 0.05), fill: ink, role: .clockHand)
        if time.second != nil {
            hand(r * 0.86, seconds * 6, max(1.4, r * 0.014), theme.warm, tail: r * 0.16)
            disc(p, max(2.5, r * 0.032), fill: theme.warm, role: .clockHand)
        }
    }

    /// The page below a supplied title, or all of it.
    private mutating func clockPage(_ reading: String) throws -> Rect {
        guard title != nil else { sceneTitle = reading; return try rest() }
        return try refinedHeading("")
    }

    mutating func refinedAnalogClock(_ time: CivilTime) throws {
        let reading = Self.reading(time), area = try clockPage(reading), line = 28.0, r = isOpen ? area.width / 2 : min(area.width / 2, (area.height - line - f.space.sm) / 2)
        guard r >= 60 else { throw GraphicsError.invalidViewport }
        let p = Point(x: area.x + area.width / 2, y: area.y + r + (isOpen ? 0 : (area.height - 2 * r - line - f.space.sm) / 2))
        // One clock says nothing about day and night, so it keeps the colours of the page.
        try refinedFace(p, r, time, night: theme.isDark)
        // A dial of twelve hours leaves the half of the day open, so the reading stands below it.
        try text(reading, in: Rect(x: area.x, y: p.y + r + f.space.sm, width: area.width, height: line), role: .clockReading, size: 17, color: theme.muted, align: .center)
        ends(at: p.y + r + f.space.sm + line)
    }

    mutating func refinedDigitalClock(_ time: CivilTime) throws {
        let reading = Self.reading(time), area = try clockPage(reading), probe = try c.measured(reading, size: 100, color: theme.ink, display: true).metrics
        // Digits have no descenders, so the ascent alone decides about the middle.
        var size = 100 * area.width / probe.width * 0.94
        if !isOpen { size = min(size, 100 * area.height / probe.ascent * 0.94) }
        let height = isOpen ? size * probe.ascent / 100 : area.height, (style, m) = try c.measured(reading, size: size, color: theme.ink, display: true)
        guard m.width <= area.width, m.ascent <= height + 1e-6 else { throw GraphicsError.textDoesNotFit }
        elements.append(SceneElement(role: .clockReading, primitive: .text(reading, x: area.x + (area.width - m.width) / 2 + m.leadingOverhang, baseline: area.y + (height + m.ascent) / 2, style: style)))
        ends(at: area.y + height)
    }

    static func clockColumns(_ count: Int) -> Int { min(4, count == 5 || count == 6 ? 3 : count) }

    mutating func refinedWorldClock(_ places: [PlaceTime]) throws {
        guard (1...12).contains(places.count) else { throw GraphicsError.invalidViewport }
        let area = try clockPage(places.map { $0.place + " " + Self.reading($0.time) }.joined(separator: ", "))
        let columns = Self.clockColumns(places.count), rows = (places.count + columns - 1) / columns, gap = f.space.xl
        let w = (area.width - Double(columns - 1) * gap) / Double(columns), name = 24.0, line = 24.0, note = places.contains { $0.note != nil } ? 18.0 : 0, words = f.space.sm + name + line + note
        let h = isOpen ? w + words : (area.height - Double(rows - 1) * gap) / Double(rows), r = min(w / 2, (h - words) / 2)
        guard r >= 45 else { throw GraphicsError.invalidViewport }
        for (i, place) in places.enumerated() {
            let x = area.x + Double(i % columns) * (w + gap), top = area.y + Double(i / columns) * (h + gap) + (h - words - 2 * r) / 2
            // From six to six the face is light, as on a phone.
            try refinedFace(Point(x: x + w / 2, y: top + r), r, place.time, night: !(6..<18).contains(place.time.hour))
            var y = top + 2 * r + f.space.sm
            let label = try c.broken(place.place, width: w, size: Scale.head, display: true, most: 1)
            try text(label.lines[0], in: Rect(x: x, y: y, width: w, height: name), role: .periodLabel, size: Scale.head, color: theme.ink, display: true, align: .center, spoken: label.cut ? place.place : nil)
            y += name
            try text(Self.reading(place.time), in: Rect(x: x, y: y, width: w, height: line), role: .clockReading, size: 17, color: theme.muted, align: .center)
            y += line
            if let note = place.note { try text(note, in: Rect(x: x, y: y, width: w, height: 18), role: .contentBody, size: Scale.label, color: theme.muted, align: .center) }
        }
        ends(at: area.y + Double(rows) * h + Double(rows - 1) * gap)
    }
}
