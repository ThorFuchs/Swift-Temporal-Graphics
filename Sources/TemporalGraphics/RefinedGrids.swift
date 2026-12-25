import TemporalCore
import TemporalFoundation

/// Years as small cells, and cells for weeks, months, quarters and years, in the refined finish.
extension Canvas {
    private func days(of year: Int) throws -> [CivilDate] {
        let span = try bridge.coverage(of: CivilDate(calendarSystem: .gregorianISO, granule: .year(year)))
        return try CivilFigureRenderer.units(CivilDateRange(first: span.first, last: span.last))
    }
    private func monthName(_ day: CivilDate) throws -> String {
        guard case let .day(y, m, _) = day.granule else { throw GraphicsError.invalidAnchor }
        return try bridge.monthName(CivilDate(calendarSystem: day.calendarSystem, granule: .month(year: y, month: m)), abbreviated: true)
    }
    /// How strong a range looks among cells without text.
    private var strength: Double { theme.isDark ? 0.6 : 0.5 }

    /// A cell without text. Marks fill it with their colours, and each keeps its own shape in the colour of the paper.
    private mutating func small(_ day: CivilDate, _ box: Rect, _ content: PeriodContent, fill: String, radius: Double) throws {
        let round = min(radius, box.width / 2, box.height / 2)
        if content.singles.contains(day) {
            elements.append(c.surface(box, role: .highlightSingle, anchor: day, fill: theme.accent, radius: round))
        } else if let marks = content.marks[day], !marks.isEmpty {
            guard marks.count <= f.layout.annotationCapacity else { throw GraphicsError.annotationOverflow }
            let n = Double(marks.count), across = box.width > box.height, gap = 1.0
            let part = ((across ? box.width : box.height) - (n - 1) * gap) / n
            for (i, item) in marks.enumerated() {
                let at = Double(i) * (part + gap)
                let piece = across ? Rect(x: box.x + at, y: box.y, width: part, height: box.height) : Rect(x: box.x, y: box.y + at, width: box.width, height: part)
                elements.append(SceneElement(role: .annotationGlyph, anchor: day, primitive: .rect(piece, fill: color(item), stroke: nil, strokeWidth: 0, radius: min(round, part / 3)), accessibilityLabel: item.rawValue))
                shape(item, at: Point(x: piece.x + piece.width / 2, y: piece.y + piece.height / 2), radius: min(3, part / 2 - 1), anchor: day)
            }
        } else {
            elements.append(c.surface(box, role: .cellSurface, anchor: day, fill: fill, radius: round))
        }
    }
    private mutating func shape(_ mark: AnnotationMark, at p: Point, radius r: Double, anchor: CivilDate) {
        guard r >= 1 else { return }
        let paper = "#FFFFFF", t = r / 3
        func q(_ dx: Double, _ dy: Double) -> Point { Point(x: p.x + dx, y: p.y + dy) }
        let primitive: Primitive = switch mark {
        case .accent: .circle(x: p.x, y: p.y, radius: r * 0.85, fill: paper)
        case .warm: .polygon([q(0, -r), q(r, 0), q(0, r), q(-r, 0)], fill: paper)
        case .secondary: .polygon([q(-t, -r), q(t, -r), q(t, -t), q(r, -t), q(r, t), q(t, t), q(t, r), q(-t, r), q(-t, t), q(-r, t), q(-r, -t), q(-t, -t)], fill: paper)
        }
        elements.append(SceneElement(role: .annotationGlyph, anchor: anchor, primitive: primitive))
    }

    // MARK: Years in weeks

    mutating func refinedYearWeeks(_ years: ClosedRange<Int>, _ content: PeriodContent) throws {
        guard years.count <= 6 else { throw GraphicsError.invalidViewport }
        let all = try years.map { try days(of: $0) }, joined = all.flatMap { $0 }
        _ = try ranged(content, in: joined)
        let tones = zip(content.ranges, try tones(of: content.ranges, in: joined)).map { ($0, $1.tone) }
        let area = try refinedHeading(years.count == 1 ? "\(years.lowerBound)" : "\(years.lowerBound)–\(years.upperBound)")
        let side = years.count == 1 ? 26.0 : 72, head = 20.0, gap = f.space.lg, step = (area.width - side) / 54, n = Double(all.count)
        guard step >= 10 else { throw GraphicsError.invalidViewport }
        let tall = try row(step, count: 7 * n, in: area.height - n * head - (n - 1) * gap, least: 10)
        for (k, days) in all.enumerated() {
            let y0 = area.y + Double(k) * (7 * tall + head + gap), x0 = area.x + side
            let offset = (try bridge.weekday(of: days[0]).rawValue - bridge.displayFirstWeekday.rawValue + 7) % 7
            if years.count > 1 {
                try text("\(years.lowerBound + k)", in: Rect(x: area.x, y: y0, width: side, height: head), role: .facetTitle, size: Scale.head, color: theme.ink, display: true)
            }
            // Every other weekday is enough to find the rows.
            for (i, name) in bridge.weekdayLabels().enumerated() where i % 2 == 0 {
                try text(name, in: Rect(x: x0 - 26, y: y0 + head + Double(i) * tall - 2, width: 24, height: tall + 4), role: .weekdayLabel, size: f.type.minimum, color: theme.muted)
            }
            let inset = min(1.2, step * 0.08)
            let boxes = days.indices.map { i in Rect(x: x0 + Double((i + offset) / 7) * step + inset, y: y0 + head + Double((i + offset) % 7) * tall + inset, width: step - 2 * inset, height: tall - 2 * inset) }
            var fills: [Int: String] = [:]
            for (range, tone) in tones { for i in days.indices where try range.contains(days[i]) { fills[i] = theme.tint(color(tone), strength) } }
            for (i, day) in days.enumerated() {
                guard case let .day(_, m, d) = day.granule else { throw GraphicsError.invalidAnchor }
                // Months take turns between two quiet tones instead of a line between them.
                let quiet = m % 2 == 1 ? theme.tint(theme.ink, theme.isDark ? 0.13 : 0.065) : theme.tint(theme.ink, theme.isDark ? 0.21 : 0.12)
                if let fill = fills[i], !content.singles.contains(day), content.marks[day] == nil {
                    elements.append(c.surface(boxes[i], role: .highlightRange, anchor: day, fill: fill, radius: 2.5))
                } else { try small(day, boxes[i], content, fill: quiet, radius: 2.5) }
                if d == 1 {
                    // The name stands above the first full column of its month.
                    let column = (i + offset + 6) / 7
                    try text(try monthName(day), in: Rect(x: x0 + Double(column) * step + inset, y: y0, width: 4 * step, height: head - 2), role: .dateMonthLabel, anchor: day, size: Scale.small, color: theme.muted)
                }
            }
        }
        ends(at: area.y + n * (7 * tall + head) + (n - 1) * gap)
    }

    // MARK: Months by days

    mutating func refinedYearDays(_ year: Int, _ content: PeriodContent) throws {
        let days = try days(of: year)
        _ = try ranged(content, in: days)
        let area = try refinedHeading("\(year)"), side = 40.0, head = 18.0, step = (area.width - side) / 31
        guard step >= 12 else { throw GraphicsError.invalidViewport }
        let tall = try row(step, count: 12, in: area.height - head, least: 13), inset = 1.5
        for d in [1] + Array(stride(from: 5, through: 30, by: 5)) {
            try text("\(d)", in: Rect(x: area.x + side + Double(d - 1) * step, y: area.y, width: step, height: head - 2), role: .dayNumber, size: Scale.small, color: theme.muted, align: .center)
        }
        var cells: [Rect] = []
        for day in days {
            guard case let .day(_, m, d) = day.granule else { throw GraphicsError.invalidAnchor }
            let top = area.y + head + Double(m - 1) * tall
            if d == 1 { try text(try monthName(day), in: Rect(x: area.x, y: top, width: side, height: tall), role: .dateMonthLabel, anchor: day, size: Scale.label, color: theme.ink) }
            let box = Rect(x: area.x + side + Double(d - 1) * step + inset, y: top + inset, width: step - 2 * inset, height: tall - 2 * inset)
            cells.append(box)
            let quiet = muted.contains(try bridge.weekday(of: day)) ? theme.tint(theme.ink, theme.isDark ? 0.21 : 0.12) : theme.tint(theme.ink, theme.isDark ? 0.13 : 0.055)
            try small(day, box, content, fill: quiet, radius: 5)
        }
        // A range is one bar in every month. Chosen and marked days stay on top of it.
        let chosen = elements.count
        try refinedBands(content, units: days, cells: cells, radius: 5, strength: strength)
        if elements.count > chosen {
            for (day, box) in zip(days, cells) where content.singles.contains(day) || content.marks[day] != nil { try small(day, box, content, fill: theme.paper, radius: 5) }
        }
        ends(at: area.y + head + 12 * tall)
    }

    // MARK: Units

    private func label(_ unit: CivilDate, years: Bool, short: Bool = false) throws -> (name: String, below: String?) {
        func month(_ y: Int, _ m: Int) throws -> CivilDate { try CivilDate(calendarSystem: .gregorianISO, granule: .month(year: y, month: m)) }
        switch unit.granule {
        case .day: return ("\(try Self.number(unit))", try bridge.dayLabels(unit).weekdayShort)
        case .week: return (try weekName(unit), try bridge.dayMonthLabel(bridge.coverage(of: unit).first))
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

    /// Filled cells with the name of their unit, for period grids and strips of weeks, months, quarters and years.
    private mutating func unitCells(_ units: [CivilDate], _ cells: [Rect], _ content: PeriodContent, years: Bool, short: Bool) throws {
        for (unit, box) in zip(units, cells) { elements.append(c.surface(box, role: .cellSurface, anchor: unit, fill: theme.missing, radius: Scale.radius)) }
        try refinedBands(content, units: units, cells: cells, radius: Scale.radius)
        for (unit, box) in zip(units, cells) {
            let chosen = content.singles.contains(unit), label = try label(unit, years: years, short: short), align = short ? Alignment.center : .leading
            if chosen { elements.append(c.surface(box, role: .highlightSingle, anchor: unit, fill: theme.accent, radius: Scale.radius)) }
            let inset = short ? 2 : 12.0, marks = content.marks[unit] ?? [], radius = 4.5
            let reserved = marks.isEmpty || short ? 0 : Double(3 * marks.count - 1) * radius + f.space.sm
            let name = Scale.head * 1.35, below = label.below == nil ? 0 : Scale.small * 1.4, dots = short && !content.marks.isEmpty ? 14.0 : 0
            guard box.height >= name + below + dots else { throw GraphicsError.invalidViewport }
            var y = box.y + (box.height - name - below - dots) / 2
            try text(label.name, in: Rect(x: box.x + inset, y: y, width: box.width - 2 * inset - reserved, height: name), role: .periodLabel, anchor: unit, size: Scale.head,
                     color: chosen ? theme.onAccent : theme.ink, display: true, align: align)
            y += name
            if let extra = label.below {
                try text(extra, in: Rect(x: box.x + inset, y: y, width: box.width - 2 * inset - reserved, height: below), role: .periodLabel, anchor: unit, size: Scale.small,
                         color: chosen ? theme.onAccent : theme.muted, align: align)
                y += below
            }
            let p = short ? Point(x: box.x + box.width / 2, y: y + 8) : Point(x: box.x + box.width - inset - Double(3 * marks.count - 1) * radius / 2, y: box.y + box.height / 2)
            try self.marks(marks, at: p, room: box.width - 4, radius: radius, anchor: unit)
        }
    }

    mutating func refinedPeriodGrid(_ range: CivilDateRange, _ content: PeriodContent) throws {
        guard range.first.granule.kind != .day, content.lines.isEmpty else { throw GraphicsError.unsupportedMode }
        let units = try CivilFigureRenderer.units(range), heading = try title(of: range), area = try refinedHeading(heading.text)
        guard units.count <= 60 else { throw GraphicsError.invalidViewport }
        let columns = min(units.count, CivilFigureRenderer.gridColumns(range.first)), rows = Double((units.count + columns - 1) / columns), gap = 6.0
        let w = (area.width - Double(columns - 1) * gap) / Double(columns), h = try row(60, count: rows, in: area.height - (rows - 1) * gap, least: 36)
        let cells = units.indices.map { Rect(x: area.x + Double($0 % columns) * (w + gap), y: area.y + Double($0 / columns) * (h + gap), width: w, height: h) }
        try unitCells(units, cells, content, years: heading.years, short: false)
        ends(at: area.y + rows * (h + gap) - gap)
    }

    mutating func refinedPeriodStrip(_ range: CivilDateRange, _ content: PeriodContent) throws {
        let units = try CivilFigureRenderer.units(range), heading = try title(of: range), area = try refinedHeading(heading.text)
        _ = try ranged(content, in: units)
        let columns = min(units.count, CivilFigureRenderer.stripColumns(range.first)), rows = Double((units.count + columns - 1) / columns), gap = f.space.md
        guard range.first.granule.kind == .day else {
            let space = 4.0, w = (area.width - Double(columns - 1) * space) / Double(columns), h = try row(52, count: rows, in: area.height - (rows - 1) * gap, least: 36)
            let cells = units.indices.map { Rect(x: area.x + Double($0 % columns) * (w + space), y: area.y + Double($0 / columns) * (h + gap), width: w, height: h) }
            try unitCells(units, cells, content, years: heading.years, short: true)
            ends(at: area.y + rows * (h + gap) - gap)
            return
        }
        // Days look like those of a week strip.
        let w = min(90, area.width / Double(columns)), disc = min(36, w - 4), months = try units.indices.contains { try $0 > 0 && Self.number(units[$0]) == 1 }
        let below = (months ? 17.0 : 0) + (content.marks.isEmpty ? 0 : 16), h = 22 + disc + below
        guard w >= 26, area.height >= rows * h + (rows - 1) * gap else { throw GraphicsError.invalidViewport }
        let cells = units.indices.map { Rect(x: area.x + Double($0 % columns) * w + (w - disc) / 2, y: area.y + Double($0 / columns) * (h + gap) + 22, width: disc, height: disc) }
        try refinedBands(content, units: units, cells: cells, radius: disc / 2)
        for (i, day) in units.enumerated() {
            let box = cells[i], x = box.x - (w - disc) / 2, number = try Self.number(day)
            try text(try bridge.dayLabels(day).weekdayShort, in: Rect(x: x, y: box.y - 22, width: w, height: 20), role: .weekdayLabel, anchor: day, size: Scale.small, color: theme.muted, align: .center)
            try refinedDay("\(number)", day, at: Point(x: x + w / 2, y: box.y + disc / 2), size: 17, disc: disc, chosen: content.singles.contains(day), quiet: muted.contains(try bridge.weekday(of: day)), display: true)
            if i > 0, number == 1 { try text(try monthName(day), in: Rect(x: x, y: box.y + disc + 1, width: w, height: 16), role: .dateMonthLabel, anchor: day, size: Scale.small, color: theme.muted, align: .center) }
            try marks(content.marks[day] ?? [], at: Point(x: x + w / 2, y: box.y + disc + below - 6), room: w, radius: 3.5, anchor: day)
        }
        ends(at: area.y + rows * (h + gap) - gap)
    }

    mutating func refinedPeriodPanels(_ range: CivilDateRange, _ content: PeriodContent) throws {
        guard range.first.granule.kind != .day else { throw GraphicsError.unsupportedMode }
        let units = try CivilFigureRenderer.units(range), heading = try title(of: range), area = try refinedHeading(heading.text), n = units.count
        guard n <= 12 else { throw GraphicsError.invalidViewport }
        _ = try ranged(content, in: units)
        let columns = n == 1 ? 1 : n <= 4 ? 2 : 3, rows = (n + columns - 1) / columns, gap = f.space.lg
        let w = (area.width - Double(columns - 1) * gap) / Double(columns), size = Scale.body, top = 36.0
        // On an open page a row is as high as its longest panel.
        var y = area.y
        let shared = (area.height - Double(rows - 1) * gap) / Double(rows)
        for row in 0..<rows {
            let mine = Array(units[(row * columns)..<min((row + 1) * columns, n)])
            let need = try mine.map { unit in try (content.lines[unit] ?? []).reduce(top) { $0 + Double(try c.broken($1, width: w - 10, size: size).lines.count) * size * 1.3 + f.space.xs + 3 } }.max() ?? top
            let h = isOpen ? max(need, 84) : shared
            guard h >= top else { throw GraphicsError.invalidViewport }
            for (i, unit) in mine.enumerated() {
                let x = area.x + Double(i) * (w + gap), label = try label(unit, years: heading.years), chosen = content.singles.contains(unit)
                let inside = try content.ranges.contains { try $0.contains(unit) }
                rule(x, y, w, chosen || inside ? 3 : f.stroke.hairline, role: chosen ? .highlightSingle : inside ? .highlightRange : .cellDivider, color: chosen ? theme.accent : inside ? theme.tint(theme.accent, 0.5) : nil, anchor: unit)
                let width = try c.measured(label.name, size: 18, color: theme.ink, display: true).metrics.width
                guard width <= w else { throw GraphicsError.textDoesNotFit }
                try text(label.name, in: Rect(x: x, y: y + 4, width: w, height: 28), role: .periodLabel, anchor: unit, size: 18, color: chosen ? theme.accentInk : theme.ink, display: true)
                if let extra = label.below { try text(extra, in: Rect(x: x + width + f.space.sm, y: y + 6, width: w - width - f.space.sm, height: 28), role: .periodLabel, anchor: unit, size: Scale.label, color: theme.muted) }
                if let marks = content.marks[unit] { try self.marks(marks, at: Point(x: x + w - Double(3 * marks.count - 1) * 2.5, y: y + 19), room: w, radius: 5, anchor: unit) }
                try chips(content.lines[unit] ?? [], x: x, y: y + top, width: w, to: y + h, size: size, anchor: unit)
            }
            y += h + gap
        }
        ends(at: y - gap)
    }

    // MARK: Month list

    mutating func refinedMonthList(_ month: CivilDate, _ content: PeriodContent) throws {
        let days = try bridge.days(in: month), ranged = try ranged(content, in: days), area = try refinedHeading(bridge.monthTitle(month))
        let gap = f.space.xl, columns = area.width >= 560 ? 2 : 1, rows = columns == 2 ? 16 : 31, w = (area.width - Double(columns - 1) * gap) / Double(columns)
        let left = 74.0, size = 13.0, line = size * 1.3
        guard w >= left + 90 else { throw GraphicsError.invalidViewport }
        // A day with several lines is higher on an open page; otherwise all rows are equal.
        let lines = try days.map { day in try (content.lines[day] ?? []).reduce(0) { $0 + (try c.broken($1, width: w - left - 10, size: size).lines.count) } }
        let shared = isOpen ? 28 : min(area.height / Double(rows), 42)
        guard shared >= line + 5 else { throw GraphicsError.invalidViewport }
        let heights = zip(days, lines).map { day, count in isOpen ? max(28, Double(count) * line + Double(max(1, content.lines[day]?.count ?? 1)) * 7 + 3) : shared }
        var y = area.y, cells: [Rect] = []
        for i in days.indices {
            if i % rows == 0 { y = area.y }
            cells.append(Rect(x: area.x + Double(i / rows) * (w + gap), y: y, width: w, height: heights[i]))
            y += heights[i]
        }
        for (i, day) in days.enumerated() {
            let box = cells[i], chosen = content.singles.contains(day), quiet = muted.contains(try bridge.weekday(of: day)), middle = box.y + 14
            let starts = try bridge.weekday(of: day) == bridge.displayFirstWeekday
            // A new week begins with a line, the days in between have none.
            if starts, i % rows != 0 { rule(box.x, box.y - f.stroke.hairline / 2, w, f.stroke.hairline, anchor: day) }
            if ranged.contains(day) {
                let begins = i == 0 || !ranged.contains(days[i - 1]), ends = i == days.count - 1 || !ranged.contains(days[i + 1])
                band(Rect(x: box.x + 2, y: middle - 12 - (begins ? 0 : middle - 12 - box.y), width: 24, height: (ends ? middle + 12 : box.y + box.height) - (begins ? middle - 12 : box.y)), fill: theme.accentSoft, radius: 12, begins: begins, ends: ends, vertical: true, anchor: day)
            }
            try refinedDay("\(i + 1)", day, at: Point(x: box.x + 14, y: middle), size: 14, disc: 24, chosen: chosen, quiet: quiet, display: true)
            try text(try bridge.dayLabels(day).weekdayShort, in: Rect(x: box.x + 34, y: middle - 12, width: left - 36, height: 24), role: .weekdayLabel, anchor: day, size: Scale.label, color: theme.muted)
            if let marks = content.marks[day] { try self.marks(marks, at: Point(x: box.x + left + Double(3 * marks.count - 1) * 2.5, y: middle), room: w - left, radius: 5, anchor: day) }
            if let supplied = content.lines[day] { try chips(supplied, x: box.x + left, y: box.y + 3.5, width: w - left, to: box.y + box.height, size: size, anchor: day) }
        }
        ends(at: cells.map { $0.y + $0.height }.max() ?? area.y)
    }
}
