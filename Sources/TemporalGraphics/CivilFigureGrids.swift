import TemporalCore
import TemporalFoundation

/// Grids whose cells are days or larger calendar units.
extension Canvas {
    private func column(of day: CivilDate) throws -> Int {
        (try bridge.weekday(of: day).rawValue - bridge.displayFirstWeekday.rawValue + 7) % 7
    }
    private func isMuted(_ day: CivilDate) throws -> Bool { muted.contains(try bridge.weekday(of: day)) }

    // MARK: Continuous weeks

    mutating func continuousWeeks(_ range: CivilDateRange, _ content: PeriodContent) throws {
        guard range.first.granule.kind == .day else { throw GraphicsError.invalidAnchor }
        let days = try CivilFigureRenderer.units(range), offset = try column(of: days[0])
        let ranged = try ranged(content, in: days)
        let area = try heading(bridge.dayRangeTitle(first: range.first, last: range.last))
        let gap = f.space.xs, rows = (days.count + offset + 6) / 7, head = lineHeight(f.type.weekday) + f.space.xs
        let w = (area.width - 6 * gap) / 7, h = (area.height - head - Double(rows - 1) * gap) / Double(rows)
        let number = lineHeight(f.type.day), markRadius = f.space.xs
        // The mark row is reserved in every mode, so the cells never move.
        guard h >= number + 2 * markRadius + 3 * f.space.xs, w >= f.type.day * 4 else { throw GraphicsError.invalidViewport }
        for (i, name) in bridge.weekdayLabels().enumerated() {
            try text(name, in: Rect(x: area.x + Double(i) * (w + gap), y: area.y, width: w, height: lineHeight(f.type.weekday)), role: .weekdayLabel, size: f.type.weekday, color: theme.muted, align: .center)
        }
        let cells = days.indices.map { i -> Rect in
            let n = i + offset
            return Rect(x: area.x + Double(n % 7) * (w + gap), y: area.y + head + Double(n / 7) * (h + gap), width: w, height: h)
        }
        bands(cells) { ranged.contains(days[$0]) }
        for (day, box) in zip(days, cells) where content.singles.contains(day) { single(box, anchor: day) }
        func month(_ i: Int) -> Int? { if days.indices.contains(i), case let .day(_, m, _) = days[i].granule { m } else { nil } }
        for (i, day) in days.enumerated() {
            guard case let .day(y, m, d) = day.granule else { throw GraphicsError.invalidAnchor }
            let box = cells[i]
            elements.append(c.surface(box, role: .cellDivider, anchor: day, stroke: theme.rule, radius: f.radius.small))
            // The contour of a month that begins inside the figure runs between the cells.
            let line = f.stroke.strong
            if month(i) != month(0) || i > 40 {
                if i >= 7, month(i - 7) != m { rule(box.x - gap / 2, box.y - gap / 2 - line / 2, w + gap, line, role: .monthContour, color: theme.muted) }
                if i >= 1, (i + offset) % 7 != 0, month(i - 1) != m { rule(box.x - gap / 2 - line / 2, box.y - gap / 2, line, h + gap, role: .monthContour, color: theme.muted) }
            }
            let top = Rect(x: box.x + f.space.sm, y: box.y + f.space.xs / 2, width: w - 2 * f.space.sm, height: number)
            try text("\(d)", in: top, role: .dayNumber, anchor: day, size: f.type.day, color: try isMuted(day) ? theme.muted : theme.ink, display: true)
            if d == 1 || i == 0 {
                let name = try bridge.monthName(CivilDate(calendarSystem: day.calendarSystem, granule: .month(year: y, month: m)), abbreviated: true)
                try text(name, in: top, role: .dateMonthLabel, anchor: day, size: f.type.caption, color: theme.muted, align: .trailing)
            }
            try marks(content.marks[day] ?? [], at: Point(x: box.x + w / 2, y: box.y + h - f.space.xs - markRadius), room: w - 2 * f.space.sm, radius: markRadius, anchor: day)
        }
    }

    // MARK: Years in weeks

    mutating func yearWeeks(_ years: ClosedRange<Int>, _ content: PeriodContent) throws {
        guard years.count <= 6 else { throw GraphicsError.invalidViewport }
        let all = try years.map { try yearDays($0) }
        let ranged = try ranged(content, in: all.flatMap { $0 })
        let area = try heading(years.count == 1 ? "\(years.lowerBound)" : "\(years.lowerBound)–\(years.upperBound)")
        let gap = f.space.lg, height = (area.height - Double(all.count - 1) * gap) / Double(all.count)
        for (i, days) in all.enumerated() {
            var box = Rect(x: area.x, y: area.y + Double(i) * (height + gap), width: area.width, height: height)
            if all.count > 1 {
                let head = lineHeight(f.type.period)
                guard height > head else { throw GraphicsError.invalidViewport }
                try text("\(years.lowerBound + i)", in: Rect(x: box.x, y: box.y, width: box.width, height: head), role: .facetTitle, size: f.type.period, color: theme.ink, display: true)
                box = Rect(x: box.x, y: box.y + head, width: box.width, height: height - head)
            }
            try weekPanel(days, in: box, content, ranged)
        }
    }

    private func yearDays(_ year: Int) throws -> [CivilDate] {
        let all = try CivilDate(calendarSystem: .gregorianISO, granule: .year(year))
        let span = try bridge.coverage(of: all)
        return try CivilFigureRenderer.units(CivilDateRange(first: span.first, last: span.last))
    }

    /// Weeks as columns, weekdays as rows, months separated by a line.
    private mutating func weekPanel(_ days: [CivilDate], in area: Rect, _ content: PeriodContent, _ ranged: Set<CivilDate>) throws {
        let offset = try column(of: days[0]), columns = (days.count + offset + 6) / 7
        let label = 3 * f.type.weekday, head = lineHeight(f.type.weekday) + f.space.xs, gap = f.space.xs / 2
        // 54 columns in every year, so equal weeks stand at equal places in all panels.
        let step = (area.width - label) / 54, tall = min((area.height - head) / 7, step * 1.6)
        guard columns <= 54, step - gap >= f.space.sm, tall >= f.type.minimum * 1.4 else { throw GraphicsError.invalidViewport }
        for (i, name) in bridge.weekdayLabels().enumerated() {
            let size = f.type.minimum
            try text(name, in: Rect(x: area.x, y: area.y + head + Double(i) * tall, width: label - f.space.xs, height: tall), role: .weekdayLabel, size: size, color: theme.muted)
        }
        for (i, day) in days.enumerated() {
            guard case let .day(y, m, d) = day.granule else { throw GraphicsError.invalidAnchor }
            let n = i + offset, x = area.x + label + Double(n / 7) * step, y0 = area.y + head + Double(n % 7) * tall
            let box = Rect(x: x + gap / 2, y: y0 + gap / 2, width: step - gap, height: tall - gap)
            compactDay(day, box, content, ranged, quiet: false)
            try marks(content.marks[day] ?? [], at: Point(x: box.x + box.width / 2, y: box.y + box.height / 2), room: box.width - 2, radius: f.space.xs / 2 + 1, anchor: day)
            if d == 1 {
                let name = try bridge.monthName(CivilDate(calendarSystem: day.calendarSystem, granule: .month(year: y, month: m)), abbreviated: true)
                try text(name, in: Rect(x: x, y: area.y, width: 4 * step, height: lineHeight(f.type.weekday)), role: .dateMonthLabel, anchor: day, size: f.type.weekday, color: theme.muted)
                if i > 0 {
                    let line = f.stroke.normal, row = Double(n % 7)
                    rule(x - line / 2, y0, line, (7 - row) * tall, role: .monthContour, color: theme.muted)
                    if row > 0 {
                        rule(x - line / 2, y0 - line / 2, step + line, line, role: .monthContour, color: theme.muted)
                        rule(x + step - line / 2, area.y + head, line, row * tall, role: .monthContour, color: theme.muted)
                    }
                }
            }
        }
    }

    /// Small cells without text: neutral, soft for a range, full for a single day.
    private mutating func compactDay(_ day: CivilDate, _ box: Rect, _ content: PeriodContent, _ ranged: Set<CivilDate>, quiet: Bool) {
        if content.singles.contains(day) {
            elements.append(c.surface(box, role: .highlightSingle, anchor: day, fill: theme.accent, radius: f.radius.small / 2))
        } else if ranged.contains(day) {
            elements.append(c.surface(box, role: .highlightRange, anchor: day, fill: theme.accentSoft, stroke: theme.accent, radius: f.radius.small / 2))
        } else {
            elements.append(c.surface(box, role: .cellSurface, anchor: day, fill: quiet ? theme.rule : theme.missing, radius: f.radius.small / 2))
        }
    }

    // MARK: Months by days

    mutating func yearDays(_ year: Int, _ content: PeriodContent) throws {
        let days = try yearDays(year), ranged = try ranged(content, in: days)
        let area = try heading("\(year)")
        let label = 4.5 * f.type.weekday, head = lineHeight(f.type.weekday), gap = f.space.xs / 2
        let step = (area.width - label) / 31, tall = min((area.height - head) / 12, step * 1.4)
        guard step >= f.type.minimum * 1.5, tall >= lineHeight(f.type.weekday) else { throw GraphicsError.invalidViewport }
        for d in [1] + Array(stride(from: 5, through: 30, by: 5)) {
            try text("\(d)", in: Rect(x: area.x + label + Double(d - 1) * step, y: area.y, width: step, height: head), role: .dayNumber, size: f.type.minimum, color: theme.muted, align: .center)
        }
        for day in days {
            guard case let .day(y, m, d) = day.granule else { throw GraphicsError.invalidAnchor }
            let top = area.y + head + Double(m - 1) * tall
            if d == 1 {
                let month = try CivilDate(calendarSystem: day.calendarSystem, granule: .month(year: y, month: m))
                try text(try bridge.monthName(month, abbreviated: true), in: Rect(x: area.x, y: top, width: label - f.space.xs, height: tall), role: .dateMonthLabel, anchor: month, size: f.type.weekday, color: theme.ink)
            }
            let box = Rect(x: area.x + label + Double(d - 1) * step + gap / 2, y: top + gap / 2, width: step - gap, height: tall - gap)
            compactDay(day, box, content, ranged, quiet: try isMuted(day))
            try marks(content.marks[day] ?? [], at: Point(x: box.x + box.width / 2, y: box.y + box.height / 2), room: box.width - 2, radius: f.space.xs / 2 + 0.5, anchor: day)
        }
    }

    // MARK: Units

    private func month(_ y: Int, _ m: Int) throws -> CivilDate { try CivilDate(calendarSystem: .gregorianISO, granule: .month(year: y, month: m)) }

    /// Name and addition of a unit. `short` is for cells of a strip.
    private func label(_ unit: CivilDate, short: Bool, years: Bool) throws -> (name: String, below: String?) {
        switch unit.granule {
        case .day:
            let day = try bridge.dayLabels(unit)
            return (day.number, day.weekdayShort)
        case let .week(_, w):
            let first = try bridge.coverage(of: unit).first
            return ("W" + Self.two(w), try bridge.dayMonthLabel(first))
        case let .month(y, m): return (try bridge.monthName(month(y, m), abbreviated: short), years ? "\(y)" : nil)
        case let .quarter(y, q):
            let first = try bridge.monthName(month(y, 3 * q - 2), abbreviated: true), last = try bridge.monthName(month(y, 3 * q), abbreviated: true)
            return (try bridge.quarterLabel(unit) + (years ? " \(y)" : ""), first + "–" + last)
        case let .year(y): return ("\(y)", nil)
        default: throw GraphicsError.invalidAnchor
        }
    }
    private func title(of range: CivilDateRange) throws -> (text: String, years: Bool) {
        func year(_ unit: CivilDate) throws -> Int {
            switch unit.granule {
            case let .week(y, _), let .month(y, _), let .quarter(y, _), let .year(y), let .day(y, _, _): y
            default: throw GraphicsError.invalidAnchor
            }
        }
        if range.first.granule.kind == .day { return (try bridge.dayRangeTitle(first: range.first, last: range.last), false) }
        let (a, b) = (try year(range.first), try year(range.last))
        return (a == b ? "\(a)" : "\(a)–\(b)", a != b)
    }

    mutating func periodStrip(_ range: CivilDateRange, _ content: PeriodContent) throws {
        let units = try CivilFigureRenderer.units(range), ranged = try ranged(content, in: units), heading = try title(of: range)
        let area = try self.heading(heading.text)
        let columns = min(units.count, CivilFigureRenderer.stripColumns(range.first)), rows = (units.count + columns - 1) / columns
        let gap = f.space.xs, w = min(140, (area.width - Double(columns - 1) * gap) / Double(columns))
        let h = min(112, (area.height - Double(rows - 1) * 2 * gap) / Double(rows))
        let name = lineHeight(f.type.day), below = lineHeight(f.type.caption), radius = f.space.xs
        guard h >= name + below + 2 * radius + 4 * f.space.xs else { throw GraphicsError.invalidViewport }
        let cells = units.indices.map { Rect(x: area.x + Double($0 % columns) * (w + gap), y: area.y + Double($0 / columns) * (h + 2 * gap), width: w, height: h) }
        bands(cells) { ranged.contains(units[$0]) }
        for (i, unit) in units.enumerated() {
            let box = cells[i], label = try label(unit, short: true, years: heading.years)
            if content.singles.contains(unit) { single(box, anchor: unit) }
            elements.append(c.surface(box, role: .cellDivider, anchor: unit, stroke: theme.rule, radius: f.radius.small))
            let day = unit.granule.kind == .day, quiet = try day && isMuted(unit)
            let inner = Rect(x: box.x + 2, y: box.y + f.space.sm, width: w - 4, height: name)
            try text(label.name, in: inner, role: day ? .dayNumber : .periodLabel, anchor: unit, size: f.type.day, color: quiet ? theme.muted : theme.ink, display: true, align: .center)
            if let extra = label.below {
                try text(extra, in: Rect(x: inner.x, y: inner.y + name, width: inner.width, height: below), role: day ? .weekdayLabel : .periodLabel, anchor: unit, size: f.type.caption, color: theme.muted, align: .center)
            }
            // The first day of every month names it, as the numbers begin again.
            if day, range.first.granule != range.last.granule, case let .day(y, m, d) = unit.granule, d == 1 || i == 0, case let .day(_, last, _) = range.last.granule,
               case let .day(_, first, _) = range.first.granule, first != last, h >= name + 2 * below + 2 * radius + 4 * f.space.xs {
                try text(try bridge.monthName(month(y, m), abbreviated: true), in: Rect(x: inner.x, y: inner.y + name + below, width: inner.width, height: below), role: .dateMonthLabel, anchor: unit, size: f.type.caption, color: theme.accentInk, align: .center)
            }
            try marks(content.marks[unit] ?? [], at: Point(x: box.x + w / 2, y: box.y + h - f.space.sm - radius), room: w - 4, radius: radius, anchor: unit)
        }
    }

    /// `calendar.period-grid` and, with room for text, `calendar.period-panels`.
    mutating func periodCells(_ range: CivilDateRange, _ content: PeriodContent, panels: Bool) throws {
        guard range.first.granule.kind != .day, panels || content.lines.isEmpty else { throw GraphicsError.unsupportedMode }
        let units = try CivilFigureRenderer.units(range), ranged = try ranged(content, in: units), heading = try title(of: range), n = units.count
        guard n <= (panels ? 12 : 60) else { throw GraphicsError.invalidViewport }
        let area = try self.heading(heading.text)
        let columns = panels ? (n == 1 ? 1 : n <= 4 ? 2 : 3) : min(n, CivilFigureRenderer.gridColumns(range.first)), rows = (n + columns - 1) / columns
        let gap = f.space.sm, w = (area.width - Double(columns - 1) * gap) / Double(columns), h = (area.height - Double(rows - 1) * gap) / Double(rows)
        let inset = panels ? f.space.md : f.layout.contentInset, radius = panels ? 6 : f.space.xs
        let nameSize = panels ? f.type.period : f.type.day, name = lineHeight(nameSize), belowSize = panels ? f.type.body : f.type.caption, below = lineHeight(belowSize)
        guard h >= 2 * inset + name + below, w > 2 * inset else { throw GraphicsError.invalidViewport }
        let cells = units.indices.map { Rect(x: area.x + Double($0 % columns) * (w + gap), y: area.y + Double($0 / columns) * (h + gap), width: w, height: h) }
        bands(cells) { ranged.contains(units[$0]) }
        for (i, unit) in units.enumerated() {
            let box = cells[i], label = try label(unit, short: false, years: heading.years), inner = Self.inset(box, inset)
            if content.singles.contains(unit) { single(box, anchor: unit) }
            elements.append(c.surface(box, role: .cellDivider, anchor: unit, stroke: theme.rule, radius: f.radius.small))
            // Three marks have their place at the right, whether they are there or not.
            let reserved = 8 * radius + f.space.xs
            try text(label.name, in: Rect(x: inner.x, y: inner.y, width: inner.width - reserved, height: name), role: .periodLabel, anchor: unit, size: nameSize, color: theme.ink, display: true)
            if let supplied = content.marks[unit] {
                let width = Double(3 * supplied.count - 1) * radius
                try marks(supplied, at: Point(x: inner.x + inner.width - width / 2, y: inner.y + name / 2), room: reserved, radius: radius, anchor: unit)
            }
            var y = inner.y + name
            if let extra = label.below {
                try text(extra, in: Rect(x: inner.x, y: y, width: inner.width, height: below), role: .periodLabel, anchor: unit, size: belowSize, color: theme.muted)
                y += below
            }
            y += f.space.xs
            for line in content.lines[unit] ?? [] {
                for part in try wrapped(line, width: inner.width, size: f.type.body) {
                    guard y + lineHeight(f.type.body) <= inner.y + inner.height + 1e-6 else { throw GraphicsError.textDoesNotFit }
                    try text(part, in: Rect(x: inner.x, y: y, width: inner.width, height: lineHeight(f.type.body)), role: .contentBody, anchor: unit, size: f.type.body, color: theme.accentInk)
                    y += lineHeight(f.type.body)
                }
            }
        }
    }
}
