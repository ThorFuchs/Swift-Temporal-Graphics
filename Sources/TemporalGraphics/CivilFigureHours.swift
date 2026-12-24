import Foundation
import TemporalCore
import TemporalFoundation

/// Hour cells and supplied entries in the nominal day. Hours are civil hours, not elapsed time:
/// a day with a clock change has the same 24 places.
extension Canvas {
    // MARK: Hour cells

    mutating func dayHours(_ day: CivilDate?, _ content: HourContent) throws {
        let slots = try (0...23).map { try HourSlot(hour: $0) }
        try check(content, slots)
        let area = try heading(day.map { try bridge.dayLabels($0).fullDate } ?? "00:00–24:00")
        let gap = f.space.xs, w = (area.width - 7 * gap) / 8, h = (area.height - 2 * gap) / 3
        let label = lineHeight(f.type.body), line = lineHeight(f.type.caption), radius = 6.0, inset = f.space.sm
        guard h >= label + 2 * line + 2 * inset else { throw GraphicsError.invalidViewport }
        let cells = slots.map { Rect(x: area.x + Double($0.hour % 8) * (w + gap), y: area.y + Double($0.hour / 8) * (h + gap), width: w, height: h) }
        bands(cells) { content.ranged.contains(slots[$0]) }
        for (slot, box) in zip(slots, cells) {
            let time = Self.two(slot.hour) + ":00", inner = Self.inset(box, inset)
            if content.singles.contains(slot) { single(box, anchor: day, spoken: time) }
            elements.append(c.surface(box, role: .cellDivider, anchor: day, stroke: theme.rule, radius: f.radius.small))
            try text(time, in: Rect(x: inner.x, y: inner.y, width: inner.width, height: label), role: .hourLabel, anchor: day, size: f.type.body, color: theme.ink)
            try marks(content.marks[slot] ?? [], at: Point(x: box.x + w / 2, y: inner.y + label + (inner.height - label) / 2), room: inner.width, radius: radius, anchor: day, spoken: time)
            for (i, value) in (content.lines[slot] ?? []).enumerated() {
                let y = inner.y + label + Double(i) * line
                guard y + line <= inner.y + inner.height + 1e-6 else { throw GraphicsError.textDoesNotFit }
                try text(value, in: Rect(x: inner.x, y: y, width: inner.width, height: line), role: .contentBody, anchor: day, size: f.type.caption, color: theme.accentInk, spoken: time + " " + value)
            }
        }
    }

    private func check(_ content: HourContent, _ slots: [HourSlot]) throws {
        let shown = Set(slots)
        guard content.singles.isSubset(of: shown), content.ranged.isSubset(of: shown), shown.isSuperset(of: content.marks.keys), shown.isSuperset(of: content.lines.keys)
        else { throw GraphicsError.invalidAnchor }
    }

    /// The seven days of a week in display order, with their dates if there are any, and the title.
    func week(_ week: WeekReference) throws -> (days: [(weekday: Weekday, date: CivilDate?)], title: String, subtitle: String?) {
        let first: CivilDate, iso: CivilDate?
        switch week {
        case .nominal:
            let order = (0..<7).compactMap { Weekday(rawValue: (bridge.displayFirstWeekday.rawValue - 1 + $0) % 7 + 1) }, names = bridge.weekdaySymbols(form: .wide)
            guard order.count == 7, names.count == 7 else { throw GraphicsError.invalidAnchor }
            return (order.map { ($0, nil) }, names[0] + "–" + names[6], nil)
        case let .isoWeek(value): first = try bridge.coverage(of: value).first; iso = value
        case let .displayWeek(day):
            first = try bridge.day(after: day, offset: -((try bridge.weekday(of: day).rawValue - bridge.displayFirstWeekday.rawValue + 7) % 7)); iso = nil
        }
        let days = try (0..<7).map { i in let day = try bridge.day(after: first, offset: i); return (weekday: try bridge.weekday(of: day), date: Optional(day)) }
        var label: String?
        if let iso, case let .week(y, w) = iso.granule { label = "\(y)-W" + Self.two(w) }
        return (days, try bridge.dayRangeTitle(first: first, last: bridge.day(after: first, offset: 6)), label)
    }
    /// `Mon` in a reference week, `Mon 14` with a date.
    func name(_ day: (weekday: Weekday, date: CivilDate?), form: WeekdaySymbolForm = .short) throws -> String {
        let place = (day.weekday.rawValue - bridge.displayFirstWeekday.rawValue + 7) % 7, name = bridge.weekdaySymbols(form: form)[place]
        guard let date = day.date else { return name }
        return name + " " + (try bridge.dayLabels(date).number.trimmingCharacters(in: .punctuationCharacters))
    }

    mutating func weekHours(_ reference: WeekReference, _ content: HourContent) throws {
        let week = try week(reference)
        let slots = try week.days.flatMap { day in try (0...23).map { try HourSlot(weekday: day.weekday, hour: $0) } }
        try check(content, slots)
        let area = try heading(week.title, subtitle: week.subtitle)
        let label = 5 * f.type.weekday, head = lineHeight(f.type.weekday), gap = f.space.xs / 2
        let w = (area.width - label) / 24, h = min((area.height - head) / 7, 2 * w)
        guard w >= 2 * f.type.minimum, h >= lineHeight(f.type.caption) + gap else { throw GraphicsError.invalidViewport }
        for hour in 0...23 {
            try text(Self.two(hour), in: Rect(x: area.x + label + Double(hour) * w, y: area.y, width: w, height: head), role: .hourLabel, size: f.type.minimum, color: theme.muted, align: .center)
        }
        for (row, day) in week.days.enumerated() {
            let top = area.y + head + Double(row) * h
            try text(try name(day), in: Rect(x: area.x, y: top, width: label - f.space.xs, height: h), role: .weekdayLabel, anchor: day.date, size: f.type.weekday, color: muted.contains(day.weekday) ? theme.muted : theme.ink)
            let cells = (0...23).map { Rect(x: area.x + label + Double($0) * w + gap / 2, y: top + gap / 2, width: w - gap, height: h - gap) }
            let mine = Array(slots[(row * 24)..<(row * 24 + 24)])
            for (slot, box) in zip(mine, cells) where !content.ranged.contains(slot) && !content.singles.contains(slot) {
                elements.append(c.surface(box, role: .cellSurface, anchor: day.date, fill: muted.contains(day.weekday) ? theme.rule : theme.missing, radius: f.radius.small))
            }
            bands(cells) { content.ranged.contains(mine[$0]) }
            for (slot, box) in zip(mine, cells) {
                let time = try name(day, form: .wide) + " " + Self.two(slot.hour) + ":00"
                if content.singles.contains(slot) { elements.append(SceneElement(role: .highlightSingle, anchor: day.date, primitive: .rect(box, fill: theme.accent, stroke: nil, strokeWidth: 0, radius: f.radius.small), accessibilityLabel: time)) }
                try marks(content.marks[slot] ?? [], at: Point(x: box.x + box.width / 2, y: box.y + box.height / 2), room: box.width - 2, radius: f.space.xs, anchor: day.date, spoken: time)
                if let lines = content.lines[slot] {
                    guard lines.count == 1 else { throw GraphicsError.textDoesNotFit }
                    try text(lines[0], in: box, role: .contentBody, anchor: day.date, size: f.type.caption, color: theme.ink, align: .center, spoken: time + " " + lines[0])
                }
            }
        }
    }

    // MARK: Entries

    mutating func dayAgenda(_ day: CivilDate?, _ window: Range<Int>, _ entries: [TimedEntry]) throws {
        let area = try heading(day.map { try bridge.dayLabels($0).fullDate } ?? Self.clock(window.lowerBound) + "–" + Self.clock(window.upperBound))
        try lanes([(nil, day)], area, window, entries)
    }
    mutating func multiDayAgenda(_ range: CivilDateRange, _ window: Range<Int>, _ entries: [TimedEntry]) throws {
        let days = try CivilFigureRenderer.units(range)
        guard range.first.granule.kind == .day, days.count <= 10 else { throw GraphicsError.invalidViewport }
        let area = try heading(bridge.dayRangeTitle(first: range.first, last: range.last))
        try lanes(days.map { (try name((try bridge.weekday(of: $0), $0)), $0) }, area, window, entries)
    }
    mutating func weekTimetable(_ reference: WeekReference, _ weekdays: [Weekday], _ window: Range<Int>, _ entries: [TimedEntry]) throws {
        let week = try week(reference), shown = week.days.filter { weekdays.contains($0.weekday) }
        // Columns follow the week, so the caller's list has to as well.
        guard !shown.isEmpty, shown.map(\.weekday) == weekdays else { throw GraphicsError.invalidAnchor }
        // A reference week has no dates, so its title names the days that are really there.
        let names = try shown.map { try name(($0.weekday, nil), form: .wide) }
        let nominal = names.count == 1 ? names[0] : names[0] + "–" + names[names.count - 1]
        let area = try heading(shown[0].date == nil ? nominal : week.title, subtitle: week.subtitle)
        try lanes(shown.map { (try name($0), $0.date) }, area, window, entries)
    }

    /// Overlapping entries stand side by side. The place depends on time and title, not on the input order.
    static func arrange(_ entries: [TimedEntry]) -> [(entry: TimedEntry, lane: Int, lanes: Int)] {
        let sorted = entries.filter { $0.minutes != nil }.sorted {
            let (a, b) = ($0.minutes ?? 0..<0, $1.minutes ?? 0..<0)
            return (a.lowerBound, -a.upperBound, $0.title, $0.note ?? "") < (b.lowerBound, -b.upperBound, $1.title, $1.note ?? "")
        }
        var out: [(entry: TimedEntry, lane: Int, lanes: Int)] = [], ends: [Int] = [], cluster = 0
        func close(_ out: inout [(entry: TimedEntry, lane: Int, lanes: Int)]) { for i in cluster..<out.count { out[i].lanes = ends.count } }
        for entry in sorted {
            guard let time = entry.minutes else { continue }
            if let last = ends.max(), time.lowerBound >= last { close(&out); cluster = out.count; ends = [] }
            let lane = ends.firstIndex { $0 <= time.lowerBound } ?? ends.count
            if lane == ends.count { ends.append(time.upperBound) } else { ends[lane] = time.upperBound }
            out.append((entry, lane, 0))
        }
        close(&out)
        return out
    }

    private mutating func lanes(_ columns: [(name: String?, date: CivilDate?)], _ area: Rect, _ window: Range<Int>, _ entries: [TimedEntry]) throws {
        guard entries.allSatisfy({ e in columns.indices.contains(e.column) && e.minutes.map { window.contains($0.lowerBound) && $0.upperBound <= window.upperBound } ?? false })
        else { throw GraphicsError.invalidAnchor }
        let axis = 4 * f.type.weekday, head = columns[0].name == nil ? f.type.minimum : lineHeight(f.type.body) + f.space.xs, foot = f.type.minimum
        let height = area.height - head - foot, unit = height / Double(window.count), gap = f.space.xs
        let w = (area.width - axis) / Double(columns.count)
        guard height > 0, w > 6 * f.type.minimum else { throw GraphicsError.invalidViewport }
        // The densest full step whose labels have room.
        guard let step = [60, 120, 180, 240, 360, 720].first(where: { Double($0) * unit >= 2 * f.type.weekday }) else { throw GraphicsError.invalidViewport }
        func y(_ minute: Int) -> Double { area.y + head + Double(minute - window.lowerBound) * unit }
        for (i, column) in columns.enumerated() {
            let x = area.x + axis + Double(i) * w
            if let name = column.name { try text(name, in: Rect(x: x, y: area.y, width: w, height: lineHeight(f.type.body)), role: .weekdayLabel, anchor: column.date, size: f.type.body, color: theme.ink, align: .center) }
            if i > 0 { rule(x, area.y + head, f.stroke.hairline, height, role: .cellDivider) }
        }
        var minute = (window.lowerBound + step - 1) / step * step
        while minute <= window.upperBound {
            rule(area.x + axis, y(minute) - f.stroke.hairline / 2, area.width - axis, f.stroke.hairline, role: .timeRule)
            let box = lineHeight(f.type.weekday)
            try text(Self.clock(minute), in: Rect(x: area.x, y: y(minute) - box / 2, width: axis - f.space.sm, height: box), role: .hourLabel, size: f.type.weekday, color: theme.muted, align: .trailing)
            minute += step
        }
        // The times are written in all entries or in none, so a missing line never looks like missing data.
        let blocks = columns.indices.flatMap { i in Self.arrange(entries.filter { $0.column == i }).map { (column: i, block: $0) } }
        let places = blocks.map { item -> Rect in
            let time = item.block.entry.minutes ?? 0..<0, lane = (w - gap) / Double(item.block.lanes)
            return Rect(x: area.x + axis + Double(item.column) * w + gap + Double(item.block.lane) * lane, y: y(time.lowerBound) + 1, width: lane - gap, height: Double(time.count) * unit - 2)
        }
        let inset = 7.0, title = f.type.weekday, small = f.type.caption
        func parts(_ entry: TimedEntry, _ box: Rect, times: Bool) throws -> [(text: String, size: Double, muted: Bool)]? {
            let width = box.width - inset - f.space.xs
            guard width > 0 else { throw GraphicsError.textDoesNotFit }
            var out = try wrapped(entry.title, width: width, size: title).map { (text: $0, size: title, muted: false) }
            if times, let time = entry.minutes {
                let text = Self.clock(time.lowerBound) + "–" + Self.clock(time.upperBound)
                guard try c.measured(text, size: small, color: theme.ink, display: false).metrics.width <= width else { return nil }
                out.append((text, small, true))
            }
            if let note = entry.note { out += try wrapped(note, width: width, size: small).map { (text: $0, size: small, muted: true) } }
            return out.reduce(0, { $0 + $1.size * 1.4 }) <= box.height ? out : nil
        }
        var written: [[(text: String, size: Double, muted: Bool)]] = []
        for times in [true, false] {
            let all = try zip(blocks, places).map { try parts($0.block.entry, $1, times: times) }
            if all.allSatisfy({ $0 != nil }) { written = all.compactMap { $0 }; break }
            if !times { throw GraphicsError.textDoesNotFit }
        }
        for ((item, box), lines) in zip(zip(blocks, places), written) {
            let entry = item.block.entry, date = columns[item.column].date, time = entry.minutes ?? 0..<0
            let spoken = [columns[item.column].name, Self.clock(time.lowerBound) + "–" + Self.clock(time.upperBound), entry.title, entry.note].compactMap { $0 }.joined(separator: ", ")
            elements.append(SceneElement(role: .timedEntry, anchor: date, primitive: .rect(box, fill: soft(entry.tone), stroke: nil, strokeWidth: 0, radius: f.radius.small), accessibilityLabel: spoken))
            rule(box.x, box.y, 3, box.height, role: .timedEntry, color: color(entry.tone), anchor: date)
            var top = box.y + min(3, (box.height - lines.reduce(0) { $0 + $1.size * 1.4 }) / 2)
            for line in lines {
                try text(line.text, in: Rect(x: box.x + inset, y: top, width: box.width - inset, height: line.size * 1.4), role: .timedEntryText, anchor: date, size: line.size, color: line.muted ? theme.muted : theme.ink)
                top += line.size * 1.4
            }
        }
    }

    mutating func agendaList(_ range: CivilDateRange, _ entries: [TimedEntry]) throws {
        let days = try CivilFigureRenderer.units(range)
        guard range.first.granule.kind == .day, entries.allSatisfy({ days.indices.contains($0.column) }), !entries.isEmpty else { throw GraphicsError.invalidAnchor }
        let one = days.count == 1
        let area = try heading(one ? bridge.dayLabels(days[0]).fullDate : bridge.dayRangeTitle(first: range.first, last: range.last))
        let time = 8.5 * f.type.body, head = 2 * f.type.period, column = area.width - time, row = lineHeight(f.type.body) + f.space.md
        guard column > 0 else { throw GraphicsError.invalidViewport }
        var y = area.y
        for (i, day) in days.enumerated() {
            // Whole days first, then by time.
            func order(_ entry: TimedEntry) -> (Int, Int, String, String) {
                (entry.minutes?.lowerBound ?? -1, entry.minutes?.upperBound ?? -1, entry.title, entry.note ?? "")
            }
            let mine = entries.filter { $0.column == i }.sorted { order($0) < order($1) }
            guard !mine.isEmpty else { continue }
            if !one {
                try text(try bridge.dayLabels(day).fullDate, in: Rect(x: area.x, y: y + f.space.xs, width: area.width, height: head), role: .weekdayLabel, anchor: day, size: f.type.day, color: theme.ink, display: true)
                y += head + f.space.xs
                rule(area.x, y, area.width, f.stroke.normal, color: theme.muted, anchor: day)
            }
            for entry in mine {
                let titles = try wrapped(entry.title, width: column, size: f.type.body), notes = try entry.note.map { try wrapped($0, width: column, size: f.type.weekday) } ?? []
                let content = Double(titles.count) * lineHeight(f.type.body) + Double(notes.count) * lineHeight(f.type.weekday), height = max(row, content + f.space.md)
                guard y + height <= area.y + area.height + 1e-6 else { throw GraphicsError.invalidViewport }
                var top = y + f.space.sm
                if let minutes = entry.minutes {
                    try text(Self.clock(minutes.lowerBound) + "–" + Self.clock(minutes.upperBound), in: Rect(x: area.x, y: top, width: time - f.space.sm, height: lineHeight(f.type.body)), role: .hourLabel, anchor: day, size: f.type.body, color: inkColor(entry.tone), display: true)
                }
                for (lines, size, tint) in [(titles, f.type.body, theme.ink), (notes, f.type.weekday, theme.muted)] {
                    for line in lines {
                        try text(line, in: Rect(x: area.x + time, y: top, width: column, height: lineHeight(size)), role: .timedEntryText, anchor: day, size: size, color: tint)
                        top += lineHeight(size)
                    }
                }
                y += height
                rule(area.x, y - f.stroke.hairline, area.width, f.stroke.hairline, anchor: day)
            }
            y += one ? 0 : f.space.sm
        }
    }
}
