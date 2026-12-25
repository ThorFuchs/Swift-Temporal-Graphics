import TemporalCore
import TemporalFoundation

/// Days, weeks and months in the refined finish.
extension Canvas {
    // MARK: Month

    /// Cells of one month: numbers in the middle, marks below them, bands and discs behind them.
    private mutating func monthCells(_ month: MonthProjection, _ content: PeriodContent, _ tones: [(range: CivilDateRange, tone: AnnotationMark)], x: Double, y: Double, w: Double, h: Double,
                                     size: Double, disc: Double, marks radius: Double, lifted: Bool) throws {
        var units: [CivilDate] = [], cells: [Rect] = []
        for (i, cell) in month.cells.enumerated() {
            guard case let .day(day) = cell else { continue }
            units.append(day)
            cells.append(Rect(x: x + Double(i % 7) * w, y: y + Double(i / 7) * h, width: w, height: h))
        }
        let lift = lifted ? radius + 1 : 0
        for (range, tone) in tones {
            let mine = try units.indices.filter { try range.contains(units[$0]) }
            var i = 0
            while i < mine.count {
                let first = mine[i]
                var last = first
                i += 1
                while i < mine.count, cells[mine[i]].y == cells[first].y { last = mine[i]; i += 1 }
                let begins = units[first] == range.first, ends = units[last] == range.last, trim = max(0, (w - disc) / 2)
                let left = cells[first].x + (begins ? trim : 0), right = cells[last].x + w - (ends ? trim : 0)
                band(Rect(x: left, y: cells[first].y + (h - disc) / 2 - lift, width: right - left, height: disc), fill: soft(tone), radius: disc / 2, begins: begins, ends: ends, anchor: units[first])
            }
        }
        for (day, box) in zip(units, cells) {
            let p = Point(x: box.x + w / 2, y: box.y + h / 2 - lift)
            try refinedDay("\(try Self.number(day))", day, at: p, size: size, disc: disc, chosen: content.singles.contains(day), quiet: month.mutedDates.contains(day))
            try marks(content.marks[day] ?? [], at: Point(x: p.x, y: p.y + size * 0.6 + radius + 2), room: w, radius: radius, anchor: day)
        }
    }
    private mutating func weekdayRow(_ labels: [String], x: Double, y: Double, w: Double, height: Double, size: Double) throws {
        for (i, label) in labels.enumerated() {
            try text(label, in: Rect(x: x + Double(i) * w, y: y, width: w, height: height), role: .weekdayLabel, size: size, color: theme.muted, align: .center)
        }
    }

    mutating func refinedMonth(_ month: MonthProjection, _ content: PeriodContent) throws {
        let days = month.cells.compactMap { if case let .day(day) = $0 { day } else { nil } }
        _ = try ranged(content, in: days)
        let area = try refinedHeading(month.title), head = 24.0, rows = Double(month.rows), w = area.width / 7
        let h = try row(52, count: rows, in: area.height - head, least: 28), disc = min(34, h - 6, w - 4)
        try weekdayRow(month.weekdayLabels, x: area.x, y: area.y, w: w, height: head, size: Scale.label)
        for i in 0..<month.rows { rule(area.x, area.y + head + Double(i) * h, area.width, f.stroke.hairline) }
        let tones = zip(content.ranges, try tones(of: content.ranges, in: days)).map { ($0, $1.tone) }
        try monthCells(month, content, tones, x: area.x, y: area.y + head, w: w, h: h, size: min(f.type.day, h * 0.5), disc: disc, marks: 3.5, lifted: !content.marks.isEmpty)
        ends(at: area.y + head + rows * h)
    }

    static func facetColumns(_ count: Int) -> Int { count == 2 || count == 4 ? 2 : 3 }

    mutating func refinedFacets(_ projection: MonthFacetProjection, _ content: PeriodContent) throws {
        let days = projection.days, months = projection.months
        _ = try ranged(content, in: days)
        let tones = zip(content.ranges, try tones(of: content.ranges, in: days)).map { ($0, $1.tone) }
        let area = try refinedHeading(projection.title), columns = Self.facetColumns(months.count), gap = f.space.xl, name = 24.0, head = 20.0
        let width = (area.width - Double(columns - 1) * gap) / Double(columns), w = width / 7
        // Months side by side have the same height, that of the longest one.
        let bands = stride(from: 0, to: months.count, by: columns).map { first in months[first..<min(first + columns, months.count)].map(\.rows).max() ?? 6 }
        let fixed = Double(bands.count) * (name + head) + Double(bands.count - 1) * f.space.lg
        let h = try row(29, count: Double(bands.reduce(0, +)), in: area.height - fixed, least: 20), disc = min(25, h - 3, w)
        guard w >= 22 else { throw GraphicsError.invalidViewport }
        var y = area.y
        for (row, weeks) in bands.enumerated() {
            for i in (row * columns)..<min((row + 1) * columns, months.count) {
                let x = area.x + Double(i % columns) * (width + gap), inset = (w - f.type.smallDay * 1.2) / 2
                try text(projection.monthLabels[i], in: Rect(x: x + inset, y: y, width: width - inset, height: name), role: .facetTitle, anchor: months[i].month, size: Scale.head, color: theme.ink, display: true)
                try weekdayRow(months[i].weekdayLabels, x: x, y: y + name, w: w, height: head, size: Scale.small)
                let mine = Set(months[i].cells.compactMap { if case let .day(day) = $0 { day } else { nil } })
                // All months make room for the marks when one has them, so that the weeks stay on one line.
                let part = PeriodContent(singles: content.singles.intersection(mine), marks: content.marks.filter { mine.contains($0.key) })
                try monthCells(months[i], part, tones, x: x, y: y + name + head, w: w, h: h, size: f.type.smallDay, disc: disc, marks: 2.6, lifted: !content.marks.isEmpty)
            }
            y += name + head + Double(weeks) * h + f.space.lg
        }
        ends(at: y - f.space.lg)
    }

    // MARK: Weeks without a break

    mutating func refinedContinuousWeeks(_ range: CivilDateRange, _ content: PeriodContent) throws {
        guard range.first.granule.kind == .day else { throw GraphicsError.invalidAnchor }
        let days = try CivilFigureRenderer.units(range), offset = (try bridge.weekday(of: days[0]).rawValue - bridge.displayFirstWeekday.rawValue + 7) % 7
        _ = try ranged(content, in: days)
        let area = try refinedHeading(bridge.dayRangeTitle(first: range.first, last: range.last)), rows = (days.count + offset + 6) / 7, head = 24.0
        // The names of the months stand in a column of their own, at the week in which they begin.
        let side = 44.0, w = (area.width - side) / 7, h = try row(44, count: Double(rows), in: area.height - head, least: 28), disc = min(32, h - 6)
        guard w >= 34 else { throw GraphicsError.invalidViewport }
        try weekdayRow(bridge.weekdayLabels(), x: area.x + side, y: area.y, w: w, height: head, size: Scale.label)
        let cells = days.indices.map { i in Rect(x: area.x + side + Double((i + offset) % 7) * w, y: area.y + head + Double((i + offset) / 7) * h, width: w, height: h) }
        for i in 0..<rows { rule(area.x + side, area.y + head + Double(i) * h, area.width - side, f.stroke.hairline) }
        let lift = content.marks.isEmpty ? 0 : 4.5
        for (range, item) in zip(content.ranges, try tones(of: content.ranges, in: days)) {
            var i = 0
            while i < item.indices.count {
                let first = item.indices[i]
                var last = first
                i += 1
                while i < item.indices.count, cells[item.indices[i]].y == cells[first].y { last = item.indices[i]; i += 1 }
                let begins = days[first] == range.first, ends = days[last] == range.last, trim = (w - disc) / 2
                let left = cells[first].x + (begins ? trim : 0), right = cells[last].x + w - (ends ? trim : 0)
                band(Rect(x: left, y: cells[first].y + (h - disc) / 2 - lift, width: right - left, height: disc), fill: soft(item.tone), radius: disc / 2, begins: begins, ends: ends, anchor: days[first])
            }
        }
        var named = -1
        for (i, day) in days.enumerated() {
            guard case let .day(y, m, d) = day.granule else { throw GraphicsError.invalidAnchor }
            let box = cells[i], p = Point(x: box.x + w / 2, y: box.y + h / 2 - lift), week = (i + offset) / 7
            if i > 0, d == 1 {
                // The step between two months, in a quiet line.
                let line = f.stroke.normal
                if week > 0 { rule(box.x, box.y - line / 2, area.x + area.width - box.x, line, role: .monthContour, color: theme.muted, anchor: day) }
                if (i + offset) % 7 != 0 {
                    rule(box.x - line / 2, box.y - line / 2, line, h + line, role: .monthContour, color: theme.muted, anchor: day)
                    rule(area.x + side, box.y + h - line / 2, box.x - area.x - side, line, role: .monthContour, color: theme.muted, anchor: day)
                }
            }
            if i == 0 && d < 25 || d == 1, week != named {
                named = week
                let name = try bridge.monthName(CivilDate(calendarSystem: day.calendarSystem, granule: .month(year: y, month: m)), abbreviated: true)
                try text(name, in: Rect(x: area.x, y: box.y, width: side, height: h), role: .dateMonthLabel, anchor: day, size: Scale.body, color: theme.ink, display: true)
            }
            try refinedDay("\(d)", day, at: p, size: Scale.head, disc: disc, chosen: content.singles.contains(day), quiet: muted.contains(try bridge.weekday(of: day)))
            try marks(content.marks[day] ?? [], at: Point(x: p.x, y: p.y + 14), room: w, radius: 3.5, anchor: day)
        }
        ends(at: area.y + head + Double(rows) * h)
    }

    // MARK: One day

    /// Weekday, number and month below each other around the middle of a box. Returns the lower edge.
    private mutating func dayFace(_ day: ProjectedCivilDay, in box: Rect, number: Double, small: Double, align: Alignment, chosen: Bool, marks: [AnnotationMark]) throws {
        let tall = number * 0.98, line = small * 1.45, extra = marks.isEmpty ? 0 : 20.0, total = tall + 2 * line + extra
        guard total <= box.height + 1e-6 else { throw GraphicsError.invalidViewport }
        var y = box.y + (box.height - total) / 2
        let ink = chosen ? theme.onAccent : theme.ink
        try text(day.labels.weekdayLong, in: Rect(x: box.x, y: y, width: box.width, height: line), role: .weekdayLabel, anchor: day.date, size: small, color: chosen ? ink : theme.accentInk, display: true, align: align)
        y += line
        // A figure has no descender, so a font with a taller line than the row still leaves the words around it free.
        let figure = try c.measured(day.labels.number.numberOnly, size: number, color: ink, display: true).metrics, over = max(0, figure.ascent + figure.descent - tall)
        try text(day.labels.number.numberOnly, in: Rect(x: box.x, y: y - over / 2, width: box.width, height: tall + over), role: .dayNumber, anchor: day.date, size: number, color: ink, display: true, align: align)
        y += tall
        try text(day.labels.monthYear, in: Rect(x: box.x, y: y, width: box.width, height: line), role: .dateMonthLabel, anchor: day.date, size: small, color: chosen ? ink : theme.muted, align: align)
        y += line
        try self.marks(marks, at: Point(x: align == .center ? box.x + box.width / 2 : box.x + Double(3 * marks.count - 1) * 2.5, y: y + 12), room: box.width, radius: 5, anchor: day.date)
    }

    mutating func refinedDayCard(_ projection: DayWeekProjection, _ content: PeriodContent) throws {
        let day = projection.days[0], days = [day.date], inside = try ranged(content, in: days).contains(day.date)
        sceneTitle = projection.title
        let area = isOpen ? Rect(x: margin, y: margin, width: size.width - 2 * margin, height: size.width - 2 * margin) : try rest()
        let chosen = content.singles.contains(day.date)
        if chosen || inside {
            elements.append(c.surface(area, role: chosen ? .highlightSingle : .highlightRange, anchor: day.date, fill: chosen ? theme.accent : theme.accentSoft, radius: 2 * Scale.radius))
        }
        let k = min(area.width / 280, area.height / 250)
        try dayFace(day, in: area, number: 140 * k, small: max(f.type.minimum, 19 * k), align: .center, chosen: chosen, marks: content.marks[day.date] ?? [])
        ends(at: area.y + area.height)
    }

    mutating func refinedDayFolio(_ projection: DayWeekProjection, _ content: PeriodContent) throws {
        let day = projection.days[0], inside = try ranged(content, in: [day.date]).contains(day.date), chosen = content.singles.contains(day.date)
        sceneTitle = projection.title
        let area = isOpen ? Rect(x: margin, y: margin, width: size.width - 2 * margin, height: 170) : try rest()
        let face = Rect(x: area.x, y: area.y, width: area.width * 0.34, height: area.height), k = min(face.width / 205, area.height / 170)
        if chosen || inside {
            elements.append(c.surface(face, role: chosen ? .highlightSingle : .highlightRange, anchor: day.date, fill: chosen ? theme.accent : theme.accentSoft, radius: 2 * Scale.radius))
        }
        try dayFace(day, in: face, number: 96 * k, small: max(f.type.minimum, 16 * k), align: .center, chosen: chosen, marks: content.marks[day.date] ?? [])
        rule(face.x + face.width + f.space.lg, area.y, f.stroke.hairline, area.height)
        ends(at: area.y + area.height)
        let lines = content.lines[day.date] ?? []
        guard !lines.isEmpty else { return }
        guard lines.count <= 3 else { throw GraphicsError.invalidText }
        // The first line is the heading of the day.
        let x = face.x + face.width + 2 * f.space.lg, width = area.x + area.width - x
        let parts = try lines.enumerated().map { i, line in
            let size = i == 0 ? 21.0 : Scale.head
            return (size: size, value: line, broken: try c.broken(line, width: width, size: size, display: i == 0, most: i == 0 ? 3 : 2))
        }
        let gap = f.space.sm, total = parts.reduce(0) { $0 + Double($1.broken.lines.count) * $1.size * 1.35 } + Double(parts.count - 1) * gap
        guard total <= area.height + 1e-6 else { throw GraphicsError.textDoesNotFit }
        var y = area.y + (area.height - total) / 2
        for (i, part) in parts.enumerated() {
            for (k, line) in part.broken.lines.enumerated() {
                try text(line, in: Rect(x: x, y: y, width: width, height: part.size * 1.35), role: .contentBody, anchor: day.date, size: part.size, color: i == 0 ? theme.ink : theme.muted, display: i == 0,
                         spoken: k == 0 && part.broken.cut ? part.value : nil)
                y += part.size * 1.35
            }
            y += gap
        }
    }

    // MARK: One week

    private func weekLabel(_ projection: DayWeekProjection) throws -> String? { try projection.isoWeek.map(weekName) }
    /// The month names a day only where it begins inside the week.
    private func monthBegins(_ i: Int, _ days: [ProjectedCivilDay]) throws -> Bool { try i > 0 && Self.number(days[i].date) == 1 }

    mutating func refinedWeekStrip(_ projection: DayWeekProjection, _ content: PeriodContent, vertical: Bool) throws {
        let days = projection.days, area = try refinedHeading(projection.title, right: weekLabel(projection)), units = days.map(\.date)
        let hasMarks = !content.marks.isEmpty, disc = 40.0
        if vertical {
            let h = try row(54, count: 7, in: area.height, least: disc + 4), x = area.x + 96
            guard area.width >= 160 else { throw GraphicsError.invalidViewport }
            let cells = units.indices.map { Rect(x: x - disc / 2, y: area.y + Double($0) * h + (h - disc) / 2, width: disc, height: disc) }
            for i in units.indices { rule(area.x, area.y + Double(i) * h, area.width, f.stroke.hairline) }
            try refinedBands(content, units: units, cells: cells, radius: disc / 2, vertical: true)
            for (i, day) in days.enumerated() {
                let y = area.y + Double(i) * h
                try text(day.labels.weekdayShort, in: Rect(x: area.x, y: y, width: 60, height: h), role: .weekdayLabel, anchor: day.date, size: Scale.body, color: theme.muted)
                try refinedDay(day.labels.number.numberOnly, day.date, at: Point(x: x, y: y + h / 2), size: 20, disc: disc, chosen: content.singles.contains(day.date), quiet: day.muted, display: true)
                if try monthBegins(i, days) {
                    try text(day.labels.monthShort, in: Rect(x: x + disc, y: y, width: area.width - 96 - disc, height: h), role: .dateMonthLabel, anchor: day.date, size: Scale.label, color: theme.muted)
                }
                try marks(content.marks[day.date] ?? [], at: Point(x: area.x + area.width - 28, y: y + h / 2), room: 56, radius: 4, anchor: day.date)
            }
            ends(at: area.y + 7 * h)
            return
        }
        let w = area.width / 7, crosses = try days.indices.contains { try monthBegins($0, days) }, below = (crosses ? 18.0 : 0) + (hasMarks ? 18 : 0)
        guard area.height >= 24 + disc + below, w >= disc else { throw GraphicsError.invalidViewport }
        let cells = units.indices.map { Rect(x: area.x + Double($0) * w + (w - disc) / 2, y: area.y + 26, width: disc, height: disc) }
        try refinedBands(content, units: units, cells: cells, radius: disc / 2)
        for (i, day) in days.enumerated() {
            let x = area.x + Double(i) * w
            try text(day.labels.weekdayShort, in: Rect(x: x, y: area.y, width: w, height: 22), role: .weekdayLabel, anchor: day.date, size: Scale.label, color: theme.muted, align: .center)
            try refinedDay(day.labels.number.numberOnly, day.date, at: Point(x: x + w / 2, y: area.y + 26 + disc / 2), size: 20, disc: disc, chosen: content.singles.contains(day.date), quiet: day.muted, display: true)
            if try monthBegins(i, days) {
                try text(day.labels.monthShort, in: Rect(x: x, y: area.y + 28 + disc, width: w, height: 18), role: .dateMonthLabel, anchor: day.date, size: Scale.label, color: theme.muted, align: .center)
            }
            try marks(content.marks[day.date] ?? [], at: Point(x: x + w / 2, y: area.y + 26 + disc + below - 6), room: w, radius: 4, anchor: day.date)
        }
        ends(at: area.y + 26 + disc + below)
    }

    mutating func refinedWeekGrid(_ projection: DayWeekProjection, _ content: PeriodContent) throws {
        let days = projection.days, units = days.map(\.date), area = try refinedHeading(projection.title, right: weekLabel(projection))
        _ = try ranged(content, in: units)
        let w = area.width / 7, inset = f.space.sm, top = 74.0, bar = 10.0
        let lanes = content.ranges.isEmpty ? 0 : bar + f.space.sm, height = isOpen ? max(170, top + 90) : area.height, disc = 38.0
        guard w >= 60, height >= top + lanes + 24 else { throw GraphicsError.invalidViewport }
        for (range, item) in zip(content.ranges, try tones(of: content.ranges, in: units)) {
            guard let first = item.indices.first, let last = item.indices.last else { continue }
            let begins = units[first] == range.first, ends = units[last] == range.last
            let left = area.x + Double(first) * w + (begins ? inset : 0), right = area.x + Double(last + 1) * w - (ends ? inset : 0)
            band(Rect(x: left, y: area.y + top, width: right - left, height: bar), fill: color(item.tone), radius: bar / 2, begins: begins, ends: ends, anchor: units[first])
        }
        for (i, day) in days.enumerated() {
            let x = area.x + Double(i) * w
            if i > 0 { rule(x, area.y, f.stroke.hairline, height) }
            let month = try monthBegins(i, days) ? " · " + day.labels.monthShort : ""
            try text(day.labels.weekdayShort + month, in: Rect(x: x + inset, y: area.y, width: w - 2 * inset, height: 20), role: .weekdayLabel, anchor: day.date, size: Scale.label, color: theme.muted)
            let chosen = content.singles.contains(day.date), number = day.labels.number.numberOnly
            if chosen { try refinedDay(number, day.date, at: Point(x: x + inset + disc / 2, y: area.y + 24 + disc / 2), size: 22, disc: disc, chosen: true, quiet: false, display: true) } else {
                try text(number, in: Rect(x: x + inset, y: area.y + 24, width: w - 2 * inset, height: disc), role: .dayNumber, anchor: day.date, size: 24, color: day.muted ? theme.muted : theme.ink, display: true)
            }
            if let marks = content.marks[day.date] {
                try self.marks(marks, at: Point(x: x + inset + Double(3 * marks.count - 1) * 2.25, y: area.y + top + 6), room: w - 2 * inset, radius: 4.5, anchor: day.date)
            }
            try chips(content.lines[day.date] ?? [], x: x + inset / 2 + 1, y: area.y + top + lanes, width: w - inset - 2, to: area.y + height, size: 13, anchor: day.date)
        }
        ends(at: area.y + height)
    }
}

extension String {
    /// `24` for the German `24.`
    var numberOnly: String { String(prefix { $0.isNumber }) }
}
