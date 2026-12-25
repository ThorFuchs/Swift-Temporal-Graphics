import TemporalCore
import TemporalFoundation

/// Hours and entries in the refined finish.
extension Canvas {
    // MARK: Hour cells

    /// Neighbouring hours of a range as one band.
    private mutating func hourBands(_ cells: [Rect], fill: String, radius: Double, anchor: CivilDate?, where member: (Int) -> Bool) {
        var i = 0
        while i < cells.count {
            guard member(i) else { i += 1; continue }
            let first = i
            while i < cells.count, member(i), cells[i].y == cells[first].y { i += 1 }
            let a = cells[first], b = cells[i - 1]
            // A range that reaches the end of a row goes on in the next one.
            let begins = first == 0 || !member(first - 1), ends = i == cells.count || !member(i)
            band(Rect(x: a.x, y: a.y, width: b.x + b.width - a.x, height: a.height), fill: fill, radius: radius, begins: begins, ends: ends, anchor: anchor)
        }
    }

    mutating func refinedDayHours(_ day: CivilDate?, _ content: HourContent) throws {
        let slots = try (0...23).map { try HourSlot(hour: $0) }
        try check(content, slots)
        let area = try refinedHeading(day.map { try bridge.dayLabels($0).fullDate } ?? "00:00–24:00"), gap = 5.0, w = (area.width - 7 * gap) / 8
        let lines = content.lines.values.map(\.count).max() ?? 0, natural = lines > 0 ? 34 + Double(min(lines, 2)) * 22 : 48
        let h = try row(natural, count: 3, in: area.height - 2 * gap, least: 34)
        let cells = slots.map { Rect(x: area.x + Double($0.hour % 8) * (w + gap), y: area.y + Double($0.hour / 8) * (h + gap), width: w, height: h) }
        for box in cells { elements.append(c.surface(box, role: .cellSurface, anchor: day, fill: theme.missing, radius: Scale.radius)) }
        hourBands(cells, fill: theme.accentSoft, radius: Scale.radius, anchor: day) { content.ranged.contains(slots[$0]) }
        for (slot, box) in zip(slots, cells) {
            let time = Self.two(slot.hour) + ":00", chosen = content.singles.contains(slot), top = lines > 0 ? 30 : h
            if chosen {
                elements.append(SceneElement(role: .highlightSingle, anchor: day, primitive: .rect(box, fill: theme.accent, stroke: nil, strokeWidth: 0, radius: Scale.radius), accessibilityLabel: time))
            }
            try text(time, in: Rect(x: box.x + 10, y: box.y, width: w - 14, height: top), role: .hourLabel, anchor: day, size: Scale.body, color: chosen ? theme.onAccent : theme.ink, display: chosen || content.ranged.contains(slot))
            let marks = content.marks[slot] ?? []
            try self.marks(marks, at: Point(x: box.x + w - 9 - Double(3 * marks.count - 1) * 2, y: box.y + top / 2), room: w - 50, radius: 4, anchor: day, spoken: time)
            try chips(content.lines[slot] ?? [], x: box.x + 4, y: box.y + top, width: w - 8, to: box.y + h - 3, size: Scale.small, anchor: day, spoken: time)
        }
        ends(at: area.y + 3 * h + 2 * gap)
    }

    mutating func refinedWeekHours(_ reference: WeekReference, _ content: HourContent) throws {
        let week = try week(reference), slots = try week.days.flatMap { day in try (0...23).map { try HourSlot(weekday: day.weekday, hour: $0) } }
        try check(content, slots)
        let right = try { if case let .isoWeek(value) = reference { try weekName(value) } else { nil } }() as String?
        let area = try refinedHeading(week.title, right: right), side = week.days[0].date == nil ? 38.0 : 58, head = 20.0, w = (area.width - side) / 24, inset = 1.5
        guard w >= 16 else { throw GraphicsError.invalidViewport }
        let h = try row(32, count: 7, in: area.height - head, least: 18)
        // Every third hour is enough to find the columns. The number stands at the line where the hour begins.
        for hour in stride(from: 0, to: 24, by: 3) {
            try text(Self.two(hour), in: Rect(x: area.x + side + Double(hour) * w + inset, y: area.y, width: 2 * w, height: head - 2), role: .hourLabel, size: Scale.small, color: theme.muted)
        }
        for (row, day) in week.days.enumerated() {
            let top = area.y + head + Double(row) * h, weekend = muted.contains(day.weekday)
            try text(try name(day), in: Rect(x: area.x, y: top, width: side - 4, height: h), role: .weekdayLabel, anchor: day.date, size: Scale.label, color: weekend ? theme.muted : theme.ink)
            let cells = (0...23).map { Rect(x: area.x + side + Double($0) * w + inset, y: top + inset, width: w - 2 * inset, height: h - 2 * inset) }
            let mine = Array(slots[(row * 24)..<(row * 24 + 24)])
            let quiet = weekend ? theme.tint(theme.ink, theme.isDark ? 0.21 : 0.12) : theme.tint(theme.ink, theme.isDark ? 0.13 : 0.055)
            for (slot, box) in zip(mine, cells) where !content.ranged.contains(slot) && !content.singles.contains(slot) {
                elements.append(c.surface(box, role: .cellSurface, anchor: day.date, fill: quiet, radius: 4))
            }
            let isRanged = mine.map(content.ranged.contains)
            hourBands(cells, fill: theme.tint(theme.accent, theme.isDark ? 0.6 : 0.5), radius: 5, anchor: day.date) { isRanged[$0] }
            for (slot, box) in zip(mine, cells) {
                let time = try name(day, form: .wide) + " " + Self.two(slot.hour) + ":00", chosen = content.singles.contains(slot)
                if chosen { elements.append(SceneElement(role: .highlightSingle, anchor: day.date, primitive: .rect(box, fill: theme.accent, stroke: nil, strokeWidth: 0, radius: 5), accessibilityLabel: time)) }
                try marks(content.marks[slot] ?? [], at: Point(x: box.x + box.width / 2, y: box.y + box.height / 2), room: box.width, radius: 3.5, anchor: day.date, spoken: time)
                if let lines = content.lines[slot] {
                    guard lines.count == 1 else { throw GraphicsError.textDoesNotFit }
                    try text(lines[0], in: box, role: .contentBody, anchor: day.date, size: Scale.small, color: chosen ? theme.onAccent : theme.ink, align: .center, spoken: time + " " + lines[0])
                }
            }
        }
        ends(at: area.y + head + 7 * h)
    }

    // MARK: Entries

    mutating func refinedDayAgenda(_ day: CivilDate?, _ window: Range<Int>, _ entries: [TimedEntry]) throws {
        let area = try refinedHeading(day.map { try bridge.dayLabels($0).fullDate } ?? Self.clock(window.lowerBound) + "–" + Self.clock(window.upperBound))
        try refinedLanes([(nil, nil, day, false)], area, window, entries)
    }
    mutating func refinedMultiDayAgenda(_ range: CivilDateRange, _ window: Range<Int>, _ entries: [TimedEntry]) throws {
        let days = try CivilFigureRenderer.units(range)
        guard range.first.granule.kind == .day, days.count <= 10 else { throw GraphicsError.invalidViewport }
        let area = try refinedHeading(bridge.dayRangeTitle(first: range.first, last: range.last))
        try refinedLanes(days.map { let weekday = try bridge.weekday(of: $0); return (try name((weekday, nil)), "\(try Self.number($0))", $0, muted.contains(weekday)) }, area, window, entries)
    }
    mutating func refinedTimetable(_ reference: WeekReference, _ weekdays: [Weekday], _ window: Range<Int>, _ entries: [TimedEntry]) throws {
        let week = try week(reference), shown = week.days.filter { weekdays.contains($0.weekday) }
        guard !shown.isEmpty, shown.map(\.weekday) == weekdays else { throw GraphicsError.invalidAnchor }
        let names = try shown.map { try name(($0.weekday, nil), form: .wide) }, dated = shown[0].date != nil
        let nominal = names.count == 1 ? names[0] : names[0] + "–" + names[names.count - 1]
        let right = try { if case let .isoWeek(value) = reference { try weekName(value) } else { nil } }() as String?
        // The columns of a reference week already name its days, so a supplied title stands alone.
        let area = try refinedHeading(dated ? week.title : title == nil ? nominal : "", right: right)
        try refinedLanes(zip(shown, names).map { day, wide in (dated ? try name((day.weekday, nil)) : wide, try day.date.map { "\(try Self.number($0))" }, day.date, false) }, area, window, entries)
    }

    /// Columns of days with entries as long as they take.
    private mutating func refinedLanes(_ columns: [(name: String?, number: String?, date: CivilDate?, quiet: Bool)], _ area: Rect, _ window: Range<Int>, _ entries: [TimedEntry]) throws {
        guard entries.allSatisfy({ e in columns.indices.contains(e.column) && e.minutes.map { window.contains($0.lowerBound) && $0.upperBound <= window.upperBound } ?? false })
        else { throw GraphicsError.invalidAnchor }
        let axis = 46.0, head = columns[0].name == nil ? 8.0 : 30, foot = 8.0, w = (area.width - axis) / Double(columns.count)
        let blocks = columns.indices.flatMap { i in Self.arrange(entries.filter { $0.column == i }).map { (column: i, block: $0) } }
        // On an open page the shortest entry has room for a line of text.
        let title = 13.0, small = Scale.small, line = title * 1.3, pad = 3.0
        let shortest = Double(entries.compactMap { $0.minutes?.count }.min() ?? 60)
        let unit = isOpen ? min(2, max(0.85, (line + 3) / shortest)) : (area.height - head - foot) / Double(window.count), height = unit * Double(window.count)
        guard height > 0, w >= 56 else { throw GraphicsError.invalidViewport }
        guard let step = [60, 120, 180, 240, 360, 720].first(where: { Double($0) * unit >= 24 }) else { throw GraphicsError.invalidViewport }
        func y(_ minute: Int) -> Double { area.y + head + Double(minute - window.lowerBound) * unit }
        for (i, column) in columns.enumerated() {
            let x = area.x + axis + Double(i) * w
            if let name = column.name {
                // Weekday quiet and number strong, in the middle of the column as one line.
                let shows = column.number != nil, wide = try c.measured(name, size: Scale.body, color: theme.ink, display: !shows).metrics.width
                let label = wide <= w - 4 ? name : try bridge.weekdaySymbols(form: .short)[((bridge.weekdaySymbols(form: .wide).firstIndex(of: name)) ?? 0)]
                let first = try c.measured(label, size: Scale.body, color: theme.ink, display: !shows).metrics.width
                let second = try column.number.map { try c.measured($0, size: Scale.body, color: theme.ink, display: true).metrics.width + 5 } ?? 0
                let left = x + (w - first - second) / 2
                try text(label, in: Rect(x: left, y: area.y, width: first, height: 22), role: .weekdayLabel, anchor: column.date, size: Scale.body, color: shows || column.quiet ? theme.muted : theme.ink, display: !shows)
                if let number = column.number {
                    try text(number, in: Rect(x: left + first + 5, y: area.y, width: second, height: 22), role: .dayNumber, anchor: column.date, size: Scale.body, color: column.quiet ? theme.muted : theme.ink, display: true)
                }
            }
            if i > 0 { rule(x, area.y + head, f.stroke.hairline, height) }
        }
        var minute = (window.lowerBound + step - 1) / step * step
        while minute <= window.upperBound {
            rule(area.x + axis, y(minute) - f.stroke.hairline / 2, area.width - axis, f.stroke.hairline, role: .timeRule)
            try text(Self.clock(minute), in: Rect(x: area.x, y: y(minute) - 9, width: axis - f.space.sm, height: 18), role: .hourLabel, size: Scale.small, color: theme.muted, align: .trailing)
            minute += step
        }
        for item in blocks {
            let entry = item.block.entry, time = entry.minutes ?? 0..<0, date = columns[item.column].date, lane = (w - 6) / Double(item.block.lanes)
            let box = Rect(x: area.x + axis + Double(item.column) * w + 3 + Double(item.block.lane) * lane, y: y(time.lowerBound) + 1, width: lane - 2, height: Double(time.count) * unit - 2)
            let clock = Self.clock(time.lowerBound) + "–" + Self.clock(time.upperBound)
            let spoken = [columns[item.column].name, clock, entry.title, entry.note].compactMap { $0 }.joined(separator: ", ")
            elements.append(SceneElement(role: .timedEntry, anchor: date, primitive: .rect(box, fill: soft(entry.tone), stroke: nil, strokeWidth: 0, radius: min(5, box.height / 3)), accessibilityLabel: spoken))
            let edge = min(4, box.height / 5)
            elements.append(c.surface(Rect(x: box.x + 4, y: box.y + edge, width: 3, height: box.height - 2 * edge), role: .timedEntry, anchor: date, fill: color(entry.tone), radius: 1.5))
            let left = box.x + 12, width = box.width - 15, ink = inkColor(entry.tone)
            let room = box.height - 2 * min(pad, max(0, (box.height - line) / 2))
            guard width >= 24, room >= title * 1.05 else { throw GraphicsError.textDoesNotFit }
            // The title comes first, then the time, then the note, each as far as there is room. The accessibility label always has all.
            let least = small * 1.35, most = max(1, Int((room + 1e-6) / line))
            let titles = try c.broken(entry.title, width: width, size: title, display: true, most: most).lines
            var top = titles.count == 1 && room < 2 * line ? box.y + (box.height - line) / 2 : box.y + pad
            for part in titles {
                try text(part, in: Rect(x: left, y: top, width: width, height: line), role: .timedEntryText, anchor: date, size: title, color: ink, display: true)
                top += line
            }
            let end = box.y + box.height - 1
            if top + least <= end, try c.measured(clock, size: small, color: ink, display: false).metrics.width <= width {
                try text(clock, in: Rect(x: left, y: top, width: width, height: least), role: .timedEntryText, anchor: date, size: small, color: ink)
                top += least
            }
            if let note = entry.note, top + least <= end {
                for part in try c.broken(note, width: width, size: small, most: Int((end - top) / least)).lines {
                    try text(part, in: Rect(x: left, y: top, width: width, height: least), role: .timedEntryText, anchor: date, size: small, color: ink)
                    top += least
                }
            }
        }
        ends(at: area.y + head + height + foot)
    }

    mutating func refinedAgendaList(_ range: CivilDateRange, _ entries: [TimedEntry]) throws {
        let days = try CivilFigureRenderer.units(range)
        guard range.first.granule.kind == .day, entries.allSatisfy({ days.indices.contains($0.column) }), !entries.isEmpty else { throw GraphicsError.invalidAnchor }
        let one = days.count == 1, area = try refinedHeading(one ? bridge.dayLabels(days[0]).fullDate : bridge.dayRangeTitle(first: range.first, last: range.last))
        let time = 100.0, x = area.x + time + 14, width = area.width - time - 14, size = Scale.head, line = size * 1.35, small = Scale.label * 1.4
        guard width >= 120 else { throw GraphicsError.invalidViewport }
        var y = area.y
        for (i, day) in days.enumerated() {
            func order(_ entry: TimedEntry) -> (Int, Int, String, String) {
                (entry.minutes?.lowerBound ?? -1, entry.minutes?.upperBound ?? -1, entry.title, entry.note ?? "")
            }
            let mine = entries.filter { $0.column == i }.sorted { order($0) < order($1) }
            guard !mine.isEmpty else { continue }
            if !one {
                if y > area.y { y += f.space.md }
                try text(try bridge.dayLabels(day).fullDate, in: Rect(x: area.x, y: y, width: area.width, height: 24), role: .weekdayLabel, anchor: day, size: Scale.body, color: theme.muted, display: true)
                y += 27
                rule(area.x, y, area.width, f.stroke.hairline, anchor: day)
                y += f.space.sm
            }
            for entry in mine {
                let titles = try c.broken(entry.title, width: width, size: size, display: true).lines, notes = try entry.note.map { try c.broken($0, width: width, size: Scale.label).lines } ?? []
                let height = Double(titles.count) * line + Double(notes.count) * small
                guard y + height <= area.y + area.height + 1e-6 else { throw GraphicsError.invalidViewport }
                if let minutes = entry.minutes {
                    try text(Self.clock(minutes.lowerBound) + "–" + Self.clock(minutes.upperBound), in: Rect(x: area.x, y: y, width: time, height: line), role: .hourLabel, anchor: day, size: Scale.body, color: theme.muted)
                }
                // An entry of the whole day has a full field instead of a time.
                if entry.minutes == nil {
                    elements.append(c.surface(Rect(x: area.x, y: y - 3, width: area.width, height: height + 6), role: .timedEntry, anchor: day, fill: soft(entry.tone), radius: Scale.radius))
                }
                elements.append(c.surface(Rect(x: area.x + time, y: y + 1, width: 3.5, height: height - 2), role: .timedEntry, anchor: day, fill: color(entry.tone), radius: 1.75))
                for part in titles {
                    try text(part, in: Rect(x: x, y: y, width: width, height: line), role: .timedEntryText, anchor: day, size: size, color: theme.ink, display: true)
                    y += line
                }
                for part in notes {
                    try text(part, in: Rect(x: x, y: y, width: width, height: small), role: .timedEntryText, anchor: day, size: Scale.label, color: theme.muted)
                    y += small
                }
                y += 14
            }
            y -= 6
        }
        ends(at: y)
    }
}
