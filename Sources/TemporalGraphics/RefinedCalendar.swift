import Foundation
import TemporalCore
import TemporalDesign
import TemporalFoundation

/// The look of a calendar.
public enum CalendarFinish: String, Sendable, CaseIterable {
    /// Every cell in its own frame, one supplied line per line, ranges as outlined cells.
    case plain
    /// Weeks between hairlines, single days as a filled disc, ranges as soft bands, entries on soft chips that break
    /// and end with an ellipsis. Without a requested size a figure is as high as its content.
    /// The `temporal` language draws it unless told otherwise.
    case refined
}

/// Draws every calendar and clock except the month folio in the refined finish.
/// The month folio is ``MonthRenderer/scene(projection:profile:mode:theme:size:finish:)``.
public struct RefinedCalendarRenderer: Sendable {
    public let tokens: DesignTokens
    public let measurer: any TextMeasurer
    public init(tokens: DesignTokens, measurer: any TextMeasurer) {
        self.tokens = tokens; self.measurer = measurer
    }

    /// `calendar.month-grid`.
    public func month(_ projection: MonthProjection, mode: MonthContentMode, theme: ThemeName, size: Size? = nil) throws -> TemporalScene {
        let content: PeriodContent = switch mode {
        case .structure: PeriodContent()
        case let .highlight(days, ranges): PeriodContent(singles: days, ranges: ranges)
        case let .annotation(marks): PeriodContent(marks: marks)
        case .content: throw GraphicsError.unsupportedMode
        }
        return try draw(theme, size, width: 640) { try $0.refinedMonth(projection, content) }
    }

    /// `calendar.multi-month`, `calendar.quarter`, `calendar.half-year` and `calendar.year`.
    public func facets(_ projection: MonthFacetProjection, mode: MonthFacetMode, theme: ThemeName, size: Size? = nil) throws -> TemporalScene {
        let content: PeriodContent = switch mode {
        case .structure: PeriodContent()
        case let .highlight(days, ranges): PeriodContent(singles: days, ranges: ranges)
        case let .annotation(marks): PeriodContent(marks: marks)
        }
        return try draw(theme, size, width: Canvas.facetColumns(projection.months.count) == 2 ? 640 : 900, fiscal: projection.fiscalIdentity) {
            try $0.refinedFacets(projection, content)
        }
    }

    /// `calendar.day-card`, `calendar.day-folio`, `calendar.week-strip` and `calendar.week-grid`.
    public func days(_ projection: DayWeekProjection, profile: DayWeekProfile, mode: DayWeekMode, presentation: GregorianPresentation,
                     theme: ThemeName, size: Size? = nil, orientation: WeekStripOrientation = .horizontal) throws -> TemporalScene {
        guard projection.days.count == (profile == .dayCard || profile == .dayFolio ? 1 : 7) else { throw GraphicsError.invalidAnchor }
        let content: PeriodContent
        switch mode {
        case .structure: content = PeriodContent()
        case let .highlight(days, ranges): content = PeriodContent(singles: days, ranges: ranges)
        case let .annotation(marks): content = PeriodContent(marks: marks)
        case let .content(lines):
            guard profile == .dayFolio || profile == .weekGrid else { throw GraphicsError.unsupportedMode }
            content = PeriodContent(lines: lines)
        }
        let width: Double = switch profile {
        case .dayCard: 320
        case .dayFolio: 680
        case .weekStrip: orientation == .vertical ? 320 : 760
        case .weekGrid: 960
        }
        return try draw(theme, size, width: width, bridge: presentation.bridge) { canvas in
            switch profile {
            case .dayCard: try canvas.refinedDayCard(projection, content)
            case .dayFolio: try canvas.refinedDayFolio(projection, content)
            case .weekStrip: try canvas.refinedWeekStrip(projection, content, vertical: orientation == .vertical)
            case .weekGrid: try canvas.refinedWeekGrid(projection, content)
            }
        }
    }

    /// Every ``CivilFigure``.
    public func figure(_ figure: CivilFigure, title: String? = nil, presentation: GregorianPresentation, mutedWeekdays: Set<Weekday> = [],
                       theme: ThemeName, size: Size? = nil) throws -> TemporalScene {
        try draw(theme, size, width: Self.width(of: figure), bridge: presentation.bridge, muted: mutedWeekdays, title: title) { canvas in
            switch figure {
            case let .continuousWeeks(range, content): try canvas.refinedContinuousWeeks(range, content)
            case let .yearWeeks(years, content): try canvas.refinedYearWeeks(years, content)
            case let .yearDays(year, content): try canvas.refinedYearDays(year, content)
            case let .periodStrip(range, content): try canvas.refinedPeriodStrip(range, content)
            case let .periodGrid(range, content): try canvas.refinedPeriodGrid(range, content)
            case let .periodPanels(range, content): try canvas.refinedPeriodPanels(range, content)
            case let .weekWheel(week, content): try canvas.refinedWeekWheel(week, content)
            case let .yearWheel(year, equal, content): try canvas.refinedYearWheel(year, equalMonths: equal, content)
            case let .layeredYear(year, content): try canvas.refinedLayeredYear(year, content)
            case let .dayHours(day, content): try canvas.refinedDayHours(day, content)
            case let .weekHours(week, content): try canvas.refinedWeekHours(week, content)
            case let .dayAgenda(day, window, entries): try canvas.refinedDayAgenda(day, window, entries)
            case let .multiDayAgenda(range, window, entries): try canvas.refinedMultiDayAgenda(range, window, entries)
            case let .weekTimetable(week, weekdays, window, entries): try canvas.refinedTimetable(week, weekdays, window, entries)
            case let .agendaList(range, entries): try canvas.refinedAgendaList(range, entries)
            case let .dayCycle(spans, marks): try canvas.refinedDayCycle(spans, marks)
            case let .analogClock(time): try canvas.refinedAnalogClock(time)
            case let .digitalClock(time): try canvas.refinedDigitalClock(time)
            case let .worldClock(places): try canvas.refinedWorldClock(places)
            case let .monthList(month, content): try canvas.refinedMonthList(month, content)
            case let .trackMatrix(year, tracks): try canvas.trackMatrix(year, tracks)
            case let .eventAgenda(month, tracks): try canvas.eventAgenda(month, tracks)
            }
        }
    }

    private static func width(of figure: CivilFigure) -> Double {
        switch figure {
        case .continuousWeeks, .monthList, .periodPanels, .dayHours: 760
        case .yearWeeks, .yearDays, .weekHours: 900
        case let .periodStrip(range, _):
            Double(min(CivilFigureRenderer.stripColumns(range.first), (try? CivilFigureRenderer.units(range).count) ?? 12)) * 58 + 80
        case let .periodGrid(range, _): range.first.granule.kind == .week ? 900 : 760
        case .weekWheel, .yearWheel: 480
        case .layeredYear: 640
        case .dayAgenda, .agendaList, .dayCycle: 640
        case let .multiDayAgenda(range, _, _): ((try? CivilFigureRenderer.units(range).count) ?? 7) > 3 ? 900 : 760
        case .weekTimetable: 900
        case .analogClock: 320
        case .digitalClock: 480
        case let .worldClock(places): Double(Canvas.clockColumns(places.count)) * 176 + 72
        case let .trackMatrix(_, tracks): max(680, 160 + 170 * Double(tracks.names.count))
        case .eventAgenda: 640
        }
    }

    /// Without a requested size the paper ends below the content.
    private func draw(_ name: ThemeName, _ size: Size?, width: Double, bridge: CalendarBridge? = nil, muted: Set<Weekday> = [], title: String? = nil,
                      fiscal: FiscalSceneIdentity? = nil, _ body: (inout Canvas) throws -> Void) throws -> TemporalScene {
        if let size {
            guard [size.width, size.height].allSatisfy({ $0.isFinite && $0 > 0 && $0 <= 100_000 }) else { throw GraphicsError.invalidViewport }
        }
        let open = 20_000.0
        var canvas = Canvas(f: try tokens.foundation(for: name), theme: try tokens.theme(name), measurer: measurer, size: size ?? Size(width: width, height: open),
                            bridge: bridge ?? CalendarBridge(localeIdentifier: "en_US", displayFirstWeekday: .monday), muted: muted, title: title)
        canvas.refined = true
        canvas.isOpen = size == nil
        try body(&canvas)
        var page = canvas.size
        if size == nil {
            page = Size(width: width, height: (canvas.bottom + canvas.margin).rounded(.up))
            canvas.elements[0] = canvas.c.surface(Rect(x: 0, y: 0, width: page.width, height: page.height), role: .surface, fill: canvas.theme.paper)
        }
        return TemporalScene(size: page, title: canvas.sceneTitle, elements: canvas.elements, fiscalIdentity: fiscal)
    }
}

/// The parts that all refined figures share.
extension Canvas {
    /// The scale of the refined finish.
    enum Scale {
        static let title = 26.0, head = 15.0, body = 14.0, label = 12.0, small = 11.0, radius = 6.0
    }
    var margin: Double { refined ? min(f.layout.margin, max(20, size.width * 0.045)) : f.layout.margin }

    /// The title, with an addition at the right edge, and the area below them. A long addition that would
    /// squeeze the title stands below it instead, on as many lines as it needs.
    mutating func refinedHeading(_ own: String, right: String? = nil) throws -> Rect {
        let width = size.width - 2 * margin, height = Scale.title * 1.3
        sceneTitle = title ?? own
        // The derived title says which period is shown, so a supplied one does not push it out.
        let below = title == nil || own.isEmpty || sceneTitle.contains(own) ? nil : own
        var room = width, lines = try c.broken(sceneTitle, width: width, size: Scale.title, display: true).lines, under: [String] = []
        if let right {
            let need = try c.measured(right, size: Scale.body, color: theme.muted, display: false).metrics.width
            let left = width - need - f.space.md
            let beside = left > 0 ? try c.broken(sceneTitle, width: left, size: Scale.title, display: true).lines : []
            if !beside.isEmpty, need <= width / 3 || beside.count == lines.count {
                try text(right, in: Rect(x: margin, y: margin + 3, width: width, height: height), role: .weekIdentity, size: Scale.body, color: theme.muted, align: .trailing)
                (room, lines) = (left, beside)
            } else {
                under = try c.broken(right, width: width, size: Scale.body).lines
            }
        }
        var y = margin
        for line in lines {
            try text(line, in: Rect(x: margin, y: y, width: room, height: height), role: .periodTitle, size: Scale.title, color: theme.ink, display: true)
            y += height
        }
        if let below {
            try text(below, in: Rect(x: margin, y: y, width: width, height: Scale.body * 1.5), role: .periodTitle, size: Scale.body, color: theme.muted)
            y += Scale.body * 1.5
        }
        for line in under {
            try text(line, in: Rect(x: margin, y: y, width: width, height: Scale.body * 1.5), role: .weekIdentity, size: Scale.body, color: theme.muted)
            y += Scale.body * 1.5
        }
        return try rest(from: y + f.space.md)
    }
    /// The page below `y`, or all of it.
    func rest(from y: Double? = nil) throws -> Rect {
        let top = y ?? margin, area = Rect(x: margin, y: top, width: size.width - 2 * margin, height: size.height - margin - top)
        guard area.width > 0, area.height > 0 else { throw GraphicsError.invalidViewport }
        return area
    }
    /// The height of each of `count` equal rows: the natural one on an open page, else what the area has, up to half as much again.
    func row(_ natural: Double, count: Double, in height: Double, least: Double) throws -> Double {
        let result = isOpen ? natural : min(height / count, natural * 1.5)
        guard result >= least else { throw GraphicsError.invalidViewport }
        return result
    }
    mutating func ends(at y: Double) { bottom = max(bottom, y) }

    // MARK: Bands

    /// A colour for every range: the accent, and another one only next to a range that has it.
    func tones(of ranges: [CivilDateRange], in units: [CivilDate]) throws -> [(tone: AnnotationMark, indices: [Int])] {
        var out: [(tone: AnnotationMark, indices: [Int])] = []
        for range in ranges {
            let mine = try units.indices.filter { try range.contains(units[$0]) }
            guard let first = mine.first, let last = mine.last else { throw GraphicsError.invalidAnchor }
            let taken = out.filter { ($0.indices.first ?? 0) <= last + 1 && first <= ($0.indices.last ?? 0) + 1 }.map(\.tone)
            let tone = [AnnotationMark.accent, .warm, .secondary].first { !taken.contains($0) } ?? .accent
            out.append((tone, mine))
        }
        return out
    }
    /// Every range as one band in each row of cells. Where the range goes on elsewhere, its end is square.
    mutating func refinedBands(_ content: PeriodContent, units: [CivilDate], cells: [Rect], radius: Double, vertical: Bool = false, strength: Double? = nil) throws {
        _ = try ranged(content, in: units)
        for (range, item) in zip(content.ranges, try tones(of: content.ranges, in: units)) {
            let fill = strength.map { theme.tint(color(item.tone), $0) } ?? soft(item.tone)
            var i = 0
            while i < item.indices.count {
                let first = item.indices[i]
                var last = first
                i += 1
                while i < item.indices.count, item.indices[i] == last + 1,
                      vertical ? cells[item.indices[i]].x == cells[first].x : cells[item.indices[i]].y == cells[first].y { last = item.indices[i]; i += 1 }
                let a = cells[first], b = cells[last]
                band(Rect(x: a.x, y: a.y, width: b.x + b.width - a.x, height: b.y + b.height - a.y), fill: fill, radius: radius,
                     begins: units[first] == range.first, ends: units[last] == range.last, vertical: vertical, anchor: units[first])
            }
        }
    }
    mutating func band(_ box: Rect, fill: String, radius: Double, begins: Bool, ends: Bool, vertical: Bool = false, anchor: CivilDate?) {
        let r = min(radius, box.width / 2, box.height / 2)
        elements.append(c.surface(box, role: .highlightRange, anchor: anchor, fill: fill, radius: r))
        func square(_ part: Rect) { elements.append(c.surface(part, role: .highlightRange, anchor: anchor, fill: fill)) }
        if !begins { square(Rect(x: box.x, y: box.y, width: vertical ? box.width : r, height: vertical ? r : box.height)) }
        if !ends {
            square(vertical ? Rect(x: box.x, y: box.y + box.height - r, width: box.width, height: r) : Rect(x: box.x + box.width - r, y: box.y, width: r, height: box.height))
        }
    }

    // MARK: Days

    /// A day number in the middle of a point, in a filled disc if the day is chosen.
    mutating func refinedDay(_ number: String, _ day: CivilDate, at p: Point, size: Double, disc: Double, chosen: Bool, quiet: Bool, display: Bool = false) throws {
        if chosen {
            elements.append(SceneElement(role: .highlightSingle, anchor: day, primitive: .circle(x: p.x, y: p.y, radius: disc / 2, fill: theme.accent)))
        }
        let color = chosen ? theme.onAccent : quiet ? theme.muted : theme.ink
        try text(number, in: Rect(x: p.x - disc / 2, y: p.y - disc / 2, width: disc, height: disc), role: .dayNumber, anchor: day, size: size, color: color,
                 display: display || chosen, align: .center)
    }
    static func number(_ day: CivilDate) throws -> Int {
        guard case let .day(_, _, d) = day.granule else { throw GraphicsError.invalidAnchor }
        return d
    }

    // MARK: Text

    /// A supplied entry on a soft chip. Returns the height it took, or nil if not even one line has room.
    @discardableResult
    mutating func chip(_ value: String, x: Double, y: Double, width: Double, room: Double, size: Double = Scale.label, anchor: CivilDate?, spoken: String? = nil,
                       tone: AnnotationMark = .accent) throws -> Double? {
        let line = size * 1.3, pad = f.space.xs, most = Int((room - pad) / line + 1e-6)
        guard most >= 1 else { return nil }
        let (lines, cut) = try c.broken(value, width: width - 2 * pad - 2, size: size, most: most), height = Double(lines.count) * line + pad
        elements.append(c.surface(Rect(x: x, y: y, width: width, height: height), role: .cellSurface, anchor: anchor, fill: soft(tone), radius: min(f.radius.small, Scale.radius)))
        for (i, part) in lines.enumerated() {
            try text(part, in: Rect(x: x + pad + 1, y: y + pad / 2 + Double(i) * line, width: width - 2 * pad, height: line), role: .contentBody, anchor: anchor, size: size,
                     color: inkColor(tone), spoken: i > 0 ? nil : spoken ?? (cut ? value : nil))
        }
        return height
    }
    /// Several entries below each other. An entry without any room is an error, because it would be missing silently.
    @discardableResult
    mutating func chips(_ values: [String], x: Double, y: Double, width: Double, to end: Double, size: Double = Scale.label, anchor: CivilDate?, spoken: String? = nil) throws -> Double {
        let least = size * 1.3 + f.space.xs, gap = 3.0
        var y = y
        for (i, value) in values.enumerated() {
            let later = Double(values.count - 1 - i) * (least + gap)
            guard let height = try chip(value, x: x, y: y, width: width, room: end - y - later, size: size, anchor: anchor, spoken: spoken.map { $0 + " " + value })
            else { throw GraphicsError.textDoesNotFit }
            y += height + gap
        }
        return values.isEmpty ? y : y - gap
    }
    /// The number of a week with the word of the language, such as `KW 51`.
    func weekName(_ week: CivilDate) throws -> String {
        guard case let .week(_, w) = week.granule else { throw GraphicsError.invalidAnchor }
        return (SheetMonth.weekWords[String(bridge.localeIdentifier.prefix(2))]?.heading ?? "W") + " \(w)"
    }
}
