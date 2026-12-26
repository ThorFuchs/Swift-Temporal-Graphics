import Foundation
import TemporalCore
import TemporalDesign
import TemporalFoundation

/// What cells anchored to civil dates carry. The dates have the granularity of the figure: days in a
/// year grid, quarters in quarter panels. A document fills at most one of the three modes.
public struct PeriodContent: Sendable {
    public var singles: Set<CivilDate>
    public var ranges: [CivilDateRange]
    public var marks: [CivilDate: [AnnotationMark]]
    public var lines: [CivilDate: [String]]
    public init(singles: Set<CivilDate> = [], ranges: [CivilDateRange] = [], marks: [CivilDate: [AnnotationMark]] = [:],
                lines: [CivilDate: [String]] = [:]) {
        self.singles = singles; self.ranges = ranges; self.marks = marks; self.lines = lines
    }
}

/// One civil hour of a nominal day, or of one weekday.
public struct HourSlot: Hashable, Sendable {
    public let weekday: Weekday?
    public let hour: Int
    public init(weekday: Weekday? = nil, hour: Int) throws {
        guard (0...23).contains(hour) else { throw TemporalValueError.invalidCoordinate }
        self.weekday = weekday; self.hour = hour
    }
}

/// What hour cells carry. Ranges are expanded by the caller; neighbours in one row draw as one band.
public struct HourContent: Sendable {
    public var singles: Set<HourSlot>
    public var ranged: Set<HourSlot>
    public var marks: [HourSlot: [AnnotationMark]]
    public var lines: [HourSlot: [String]]
    public init(singles: Set<HourSlot> = [], ranged: Set<HourSlot> = [], marks: [HourSlot: [AnnotationMark]] = [:],
                lines: [HourSlot: [String]] = [:]) {
        self.singles = singles; self.ranged = ranged; self.marks = marks; self.lines = lines
    }
}

/// A week with dates, or a reference week that has weekdays only.
public enum WeekReference: Sendable {
    case nominal
    case isoWeek(CivilDate)
    case displayWeek(containing: CivilDate)
}

/// A supplied entry with its place in the nominal day, in minutes from midnight. It never crosses midnight.
public struct TimedEntry: Sendable {
    public let column: Int
    /// `nil` for an entry of the whole day, which only the agenda list admits.
    public let minutes: Range<Int>?
    public let title: String
    public let note: String?
    public let tone: AnnotationMark
    /// `column` counts the days of the figure from zero.
    public init(column: Int, minutes: Range<Int>?, title: String, note: String? = nil, tone: AnnotationMark = .accent) throws {
        guard column >= 0, minutes.map({ $0.lowerBound >= 0 && $0.upperBound <= 1440 && !$0.isEmpty }) ?? true
        else { throw TemporalValueError.invalidCoordinate }
        self.column = column; self.minutes = minutes; self.title = title; self.note = note; self.tone = tone
    }
}

/// A stretch of the 24-hour dial in minutes. `end` before `start` runs through midnight.
public struct DialSpan: Sendable {
    public let start, end: Int
    public let label: String?
    public let tone: AnnotationMark
    public init(start: Int, end: Int, label: String? = nil, tone: AnnotationMark = .accent) throws {
        guard (0..<1440).contains(start), (0...1440).contains(end), start != end
        else { throw TemporalValueError.invalidCoordinate }
        self.start = start; self.end = end; self.label = label; self.tone = tone
    }
    /// Length in minutes, through midnight if necessary.
    public var length: Int { end > start ? end - start : end + 1440 - start }
}
public struct DialMark: Sendable {
    public let minute: Int
    public let label: String?
    public let mark: AnnotationMark
    public init(minute: Int, label: String? = nil, mark: AnnotationMark = .accent) throws {
        guard (0..<1440).contains(minute) else { throw TemporalValueError.invalidCoordinate }
        self.minute = minute; self.label = label; self.mark = mark
    }
}

/// A supplied local time with its place. Nothing is converted between zones.
public struct PlaceTime: Sendable {
    public let place: String
    public let time: CivilTime
    public let note: String?
    public init(place: String, time: CivilTime, note: String? = nil) {
        self.place = place; self.time = time; self.note = note
    }
}

/// The calendars and clocks of catalogue R2 that lie beyond single months, days and weeks.
public enum CivilFigure: Sendable {
    /// `calendar.continuous-week-grid`: week rows without a break at months or years.
    case continuousWeeks(CivilDateRange, PeriodContent)
    /// `calendar.year-week-grid` with one year, `calendar.multi-year` with several.
    case yearWeeks(ClosedRange<Int>, PeriodContent)
    /// `calendar.year-day-matrix`: months as rows, days of the month as columns.
    case yearDays(Int, PeriodContent)
    /// `calendar.period-strip`: one ordered sequence of equal units.
    case periodStrip(CivilDateRange, PeriodContent)
    /// `calendar.period-grid`: one cell per week, month, quarter or year.
    case periodGrid(CivilDateRange, PeriodContent)
    /// `calendar.period-panels`: large cells with their own text.
    case periodPanels(CivilDateRange, PeriodContent)
    /// `calendar.radial-week`: seven equal sectors.
    case weekWheel(WeekReference, PeriodContent)
    /// `calendar.radial-year`: month sectors, as wide as their days or all equal.
    case yearWheel(Int, equalMonths: Bool, PeriodContent)
    /// `calendar.layered-year-wheel`: quarters, months, ISO weeks and days on one day-proportional angle.
    case layeredYear(Int, PeriodContent)
    /// `calendar.day-hour-grid`: 24 cells of a date or of a nominal day.
    case dayHours(CivilDate?, HourContent)
    /// `calendar.week-hour-matrix`: weekdays by hours.
    case weekHours(WeekReference, HourContent)
    /// `calendar.day-agenda` with one day, or `nil` for a nominal day.
    case dayAgenda(CivilDate?, window: Range<Int>, [TimedEntry])
    /// `calendar.multi-day-agenda`: one column per day.
    case multiDayAgenda(CivilDateRange, window: Range<Int>, [TimedEntry])
    /// `calendar.week-timetable`. The columns of the entries count within `weekdays`.
    case weekTimetable(WeekReference, weekdays: [Weekday], window: Range<Int>, [TimedEntry])
    /// `calendar.agenda-list`: text rows in time order.
    case agendaList(CivilDateRange, [TimedEntry])
    /// `clock.day-cycle`: spans or marks on a 24-hour dial.
    case dayCycle(spans: [DialSpan], marks: [DialMark])
    case analogClock(CivilTime)
    case digitalClock(CivilTime)
    case worldClock([PlaceTime])
    /// `calendar.month-list`: one row for each day of a month.
    case monthList(CivilDate, PeriodContent)
    /// `astronomy.annual-track-matrix`: supplied events, months as rows and up to six tracks as columns.
    case trackMatrix(Int, EventTracks)
    /// `astronomy.month-event-agenda`: the supplied events of a month in the order of their days.
    case eventAgenda(CivilDate, EventTracks)
}

/// Draws a ``CivilFigure``. The geometry depends on the figure and the size, never on the theme.
/// Whatever does not fit is an error; nothing is shrunk below the smallest type or left out.
public struct CivilFigureRenderer: Sendable {
    public let tokens: DesignTokens
    public let measurer: any TextMeasurer
    public init(tokens: DesignTokens, measurer: any TextMeasurer) {
        self.tokens = tokens; self.measurer = measurer
    }

    /// The size a figure draws at when none is asked for.
    public static func defaultSize(for figure: CivilFigure) -> Size {
        // Swift 6.1 needs the sums in small steps.
        func rows(_ range: CivilDateRange, columns: Int) -> Double {
            let count = (try? units(range).count) ?? 1
            return (Double(count) / Double(columns)).rounded(.up)
        }
        switch figure {
        case let .continuousWeeks(range, _):
            let weeks: Int = (try? weekRows(range)) ?? 4
            return Size(width: 900, height: 200 + Double(max(4, weeks)) * 72)
        case let .yearWeeks(years, _): return Size(width: 960, height: 120 + Double(years.count) * 200)
        case .yearDays: return Size(width: 960, height: 560)
        case let .periodStrip(range, _):
            return Size(width: 1000, height: 150 + 124 * rows(range, columns: stripColumns(range.first)))
        case let .periodGrid(range, _):
            let height: Double = 150 + 84 * rows(range, columns: gridColumns(range.first))
            return Size(width: 900, height: max(540, height))
        case .periodPanels: return Size(width: 900, height: 620)
        case .weekWheel, .yearWheel, .dayCycle: return Size(width: 900, height: 600)
        case .layeredYear: return Size(width: 900, height: 760)
        case .dayHours: return Size(width: 900, height: 520)
        case .weekHours: return Size(width: 1080, height: 520)
        case .dayAgenda, .multiDayAgenda, .weekTimetable: return Size(width: 960, height: 680)
        case let .agendaList(range, entries):
            let notes = entries.count { $0.note != nil }
            let headings = range.first == range.last ? 0 : Set(entries.map(\.column)).count
            let lines: Double = Double(entries.count) * 40 + Double(notes) * 18
            return Size(width: 760, height: 170 + lines + Double(headings) * 60)
        case .analogClock: return Size(width: 480, height: 520)
        case .digitalClock: return Size(width: 640, height: 320)
        case let .worldClock(places): return Size(width: 900, height: places.count > 4 ? 640 : 380)
        case let .monthList(_, content):
            // Rows for two lines where a day has two, or one that may wrap.
            let tall = content.lines.values.contains { $0.count > 1 || $0.contains { $0.count > 32 } }
            return Size(width: 800, height: 160 + 16 * (tall ? 40 : 26))
        case let .trackMatrix(_, tracks): return Size(width: max(720, 160 + 200 * Double(tracks.names.count)), height: 800)
        case let .eventAgenda(_, tracks): return Size(width: 720, height: 180 + 56 * Double(tracks.events.count))
        }
    }

    /// - Parameter title: replaces the title that follows from the period or the time.
    public func scene(_ figure: CivilFigure, title: String? = nil, presentation: GregorianPresentation,
                      mutedWeekdays: Set<Weekday> = [], theme name: ThemeName, size: Size? = nil) throws -> TemporalScene {
        let size = size ?? Self.defaultSize(for: figure)
        guard [size.width, size.height].allSatisfy({ $0.isFinite && $0 > 0 && $0 <= 100_000 }) else { throw GraphicsError.invalidViewport }
        var canvas = Canvas(f: try tokens.foundation(for:name), theme: try tokens.theme(name), measurer: measurer, size: size,
                            bridge: presentation.bridge, muted: mutedWeekdays, title: title)
        switch figure {
        case let .continuousWeeks(range, content): try canvas.continuousWeeks(range, content)
        case let .yearWeeks(years, content): try canvas.yearWeeks(years, content)
        case let .yearDays(year, content): try canvas.yearDays(year, content)
        case let .periodStrip(range, content): try canvas.periodStrip(range, content)
        case let .periodGrid(range, content): try canvas.periodCells(range, content, panels: false)
        case let .periodPanels(range, content): try canvas.periodCells(range, content, panels: true)
        case let .weekWheel(week, content): try canvas.weekWheel(week, content)
        case let .yearWheel(year, equal, content): try canvas.yearWheel(year, equalMonths: equal, content)
        case let .layeredYear(year, content): try canvas.layeredYear(year, content)
        case let .dayHours(day, content): try canvas.dayHours(day, content)
        case let .weekHours(week, content): try canvas.weekHours(week, content)
        case let .dayAgenda(day, window, entries): try canvas.dayAgenda(day, window, entries)
        case let .multiDayAgenda(range, window, entries): try canvas.multiDayAgenda(range, window, entries)
        case let .weekTimetable(week, weekdays, window, entries): try canvas.weekTimetable(week, weekdays, window, entries)
        case let .agendaList(range, entries): try canvas.agendaList(range, entries)
        case let .dayCycle(spans, marks): try canvas.dayCycle(spans, marks)
        case let .analogClock(time): try canvas.analogClock(time)
        case let .digitalClock(time): try canvas.digitalClock(time)
        case let .worldClock(places): try canvas.worldClock(places)
        case let .monthList(month, content): try canvas.monthList(month, content)
        case let .trackMatrix(year, tracks): try canvas.trackMatrix(year, tracks)
        case let .eventAgenda(month, tracks): try canvas.eventAgenda(month, tracks)
        }
        return TemporalScene(size: size, title: canvas.sceneTitle, elements: canvas.elements)
    }

    // MARK: Units

    private static let structural = CalendarBridge(localeIdentifier: "en_US", displayFirstWeekday: .monday)

    /// Every unit of a range, in order. At most 1100 days or 120 larger units.
    public static func units(_ range: CivilDateRange) throws -> [CivilDate] {
        let bridge = structural, limit = range.first.granule.kind == .day ? 1100 : 120
        var out = [range.first]
        while let last = out.last, last != range.last {
            guard out.count < limit else { throw GraphicsError.invalidViewport }
            let next: DateGranule
            switch last.granule {
            case .day: out.append(try bridge.day(after: last)); continue
            case .week: out.append(try bridge.isoWeek(of: bridge.day(after: bridge.coverage(of: last).last))); continue
            case let .month(y, m): next = m == 12 ? .month(year: y + 1, month: 1) : .month(year: y, month: m + 1)
            case let .quarter(y, q): next = q == 4 ? .quarter(year: y + 1, quarter: 1) : .quarter(year: y, quarter: q + 1)
            case let .year(y): next = .year(y + 1)
            default: throw GraphicsError.invalidAnchor
            }
            out.append(try CivilDate(calendarSystem: last.calendarSystem, granule: next))
        }
        return out
    }
    static func weekRows(_ range: CivilDateRange) throws -> Int { (try units(range).count + 12) / 7 }
    static func gridColumns(_ unit: CivilDate) -> Int { switch unit.granule.kind { case .week: 8; case .year: 5; default: 4 } }
    static func stripColumns(_ unit: CivilDate) -> Int {
        switch unit.granule.kind { case .day: 16; case .week: 13; case .month: 12; case .quarter: 8; default: 10 }
    }
}

enum Alignment { case leading, center, trailing }

/// Collects the elements of one figure and holds what all figures share: heading, text, cells and sectors.
struct Canvas {
    let f: DesignTokens.FoundationTokens
    let theme: DesignTokens.Theme
    let c: MonthComponents
    let size: Size
    let bridge: CalendarBridge
    let muted: Set<Weekday>
    let title: String?
    var sceneTitle = ""
    var elements: [SceneElement]
    /// Whether the figure draws in the refined finish, on a page that ends below its content, and where that is.
    var refined = false, isOpen = false, bottom = 0.0

    init(f: DesignTokens.FoundationTokens, theme: DesignTokens.Theme, measurer: any TextMeasurer, size: Size, bridge: CalendarBridge,
         muted: Set<Weekday>, title: String?) {
        self.f = f; self.theme = theme; self.size = size; self.bridge = bridge; self.muted = muted; self.title = title
        c = MonthComponents(f: f, theme: theme, measurer: measurer)
        elements = [c.surface(Rect(x: 0, y: 0, width: size.width, height: size.height), role: .surface, fill: theme.paper)]
    }

    // MARK: Heading

    /// Writes title and subtitle, returns the area below them.
    mutating func heading(_ own: String, subtitle: String? = nil) throws -> Rect {
        let margin = f.layout.margin, width = size.width - 2 * margin
        let text = title ?? own
        // The derived title says which period is shown, so a supplied one does not push it out.
        let below = title == nil ? subtitle : [own, subtitle].compactMap { $0 }.joined(separator: " · ")
        sceneTitle = text
        try self.text(text, in: Rect(x: margin, y: margin, width: width, height: f.type.title * 1.5), role: .periodTitle, size: f.type.title, color: theme.ink, display: true)
        var y = margin + f.type.title * 1.5
        if let below {
            try self.text(below, in: Rect(x: margin, y: y, width: width, height: f.type.subtitle * 1.5), role: .periodTitle, size: f.type.subtitle, color: theme.muted)
            y += f.type.subtitle * 1.5
        }
        y += f.space.lg
        let height = size.height - margin - y
        guard width > 0, height > 0 else { throw GraphicsError.invalidViewport }
        return Rect(x: margin, y: y, width: width, height: height)
    }

    // MARK: Text

    /// One line, centred vertically in its box.
    mutating func text(_ value: String, in box: Rect, role: ComponentRole, anchor: CivilDate? = nil, size: Double, color: String,
                       display: Bool = false, align: Alignment = .leading, spoken: String? = nil) throws {
        let (style, m) = try c.measured(value, size: size, color: color, display: display)
        // Some faces ask for much air: Source Sans 3 has a line of 1.42 times its size. Letters need 1.2 times, and
        // the refined finish sets its lines as close as that.
        let line = refined ? min(m.ascent + m.descent, size * 1.2) : m.ascent + m.descent
        guard m.width <= box.width + 1e-6, line <= box.height + 1e-6 else { throw GraphicsError.textDoesNotFit }
        let free = box.width - m.width
        let x = box.x + m.leadingOverhang + (align == .leading ? 0 : align == .center ? free / 2 : free)
        elements.append(SceneElement(role: role, anchor: anchor, primitive: .text(value, x: x, baseline: box.y + (box.height + m.ascent - m.descent) / 2, style: style),
                                     accessibilityLabel: spoken))
    }
    /// One line centred on a point.
    mutating func text(_ value: String, at p: Point, role: ComponentRole, anchor: CivilDate? = nil, size: Double, color: String, display: Bool = false) throws {
        let m = try c.measured(value, size: size, color: color, display: display).metrics, height = m.ascent + m.descent
        let box = Rect(x: p.x - m.width / 2, y: p.y - height / 2, width: m.width, height: height)
        guard box.x >= 0, box.y >= 0, box.x + box.width <= self.size.width, box.y + height <= self.size.height else { throw GraphicsError.textDoesNotFit }
        try text(value, in: box, role: role, anchor: anchor, size: size, color: color, display: display)
    }
    /// Breaks at spaces. A word that is wider than the line does not fit.
    func wrapped(_ value: String, width: Double, size: Double) throws -> [String] {
        var lines: [String] = []
        for word in value.split(separator: " ").map(String.init) {
            guard try c.measured(word, size: size, color: theme.ink, display: false).metrics.width <= width else { throw GraphicsError.textDoesNotFit }
            if let last = lines.last, try c.measured(last + " " + word, size: size, color: theme.ink, display: false).metrics.width <= width {
                lines[lines.count - 1] = last + " " + word
            } else { lines.append(word) }
        }
        guard !lines.isEmpty else { throw GraphicsError.invalidText }
        return lines
    }
    func lineHeight(_ size: Double) -> Double { size * 1.5 }

    // MARK: Marks and shapes

    mutating func rule(_ x: Double, _ y: Double, _ width: Double, _ height: Double, role: ComponentRole = .cellDivider, color: String? = nil, anchor: CivilDate? = nil) {
        elements.append(c.surface(Rect(x: x, y: y, width: width, height: height), role: role, anchor: anchor, fill: color ?? theme.rule))
    }
    func color(_ tone: AnnotationMark) -> String {
        switch tone { case .accent: theme.accent; case .warm: theme.warm; case .secondary: theme.secondary }
    }
    /// The colour of words in a tone.
    func inkColor(_ tone: AnnotationMark) -> String {
        switch tone { case .accent: theme.accentInk; case .warm: theme.warmInk; case .secondary: theme.secondaryInk }
    }
    func soft(_ tone: AnnotationMark) -> String {
        switch tone { case .accent: theme.accentSoft; case .warm: theme.warmSoft; case .secondary: theme.secondarySoft }
    }
    /// The three marks differ in shape, not only in colour.
    mutating func mark(_ mark: AnnotationMark, at p: Point, radius r: Double, anchor: CivilDate? = nil, spoken: String? = nil) {
        func q(_ dx: Double, _ dy: Double) -> Point { Point(x: p.x + dx, y: p.y + dy) }
        let t = min(f.stroke.normal, r / 2)
        let shape: Primitive = switch mark {
        case .accent: .circle(x: p.x, y: p.y, radius: r, fill: theme.accent)
        case .warm: .polygon([q(0, -r), q(r, 0), q(0, r), q(-r, 0)], fill: theme.warm)
        case .secondary: .polygon([q(-t, -r), q(t, -r), q(t, -t), q(r, -t), q(r, t), q(t, t), q(t, r), q(-t, r), q(-t, t), q(-r, t), q(-r, -t), q(-t, -t)], fill: theme.secondary)
        }
        elements.append(SceneElement(role: mark == .accent ? .annotationDot : .annotationGlyph, anchor: anchor, primitive: shape,
                                     accessibilityLabel: [spoken, mark.rawValue].compactMap { $0 }.joined(separator: " ")))
    }
    /// A row of marks around a point.
    mutating func marks(_ all: [AnnotationMark], at p: Point, room: Double, radius r: Double, anchor: CivilDate? = nil, spoken: String? = nil) throws {
        guard !all.isEmpty else { return }
        let gap = r, width = Double(all.count) * 2 * r + Double(all.count - 1) * gap
        guard all.count <= f.layout.annotationCapacity, width <= room else { throw GraphicsError.annotationOverflow }
        for (i, item) in all.enumerated() {
            mark(item, at: Point(x: p.x - width / 2 + r + Double(i) * (2 * r + gap), y: p.y), radius: r, anchor: anchor, spoken: spoken)
        }
    }

    /// Clockwise from the top, in degrees.
    static func around(_ p: Point, _ radius: Double, _ degrees: Double) -> Point {
        let a = degrees * .pi / 180
        return Point(x: p.x + radius * sin(a), y: p.y - radius * cos(a))
    }
    mutating func sector(_ p: Point, inner: Double, outer: Double, from: Double, to: Double, fill: String, role: ComponentRole = .periodSector,
                         anchor: CivilDate? = nil, spoken: String? = nil) {
        // Pieces of one degree stay within a hundredth of a point of the arc at every admitted radius of a page.
        let n = max(2, Int((to - from).rounded(.up)))
        let turns = (0...n).map { from + (to - from) * Double($0) / Double(n) }
        let points = turns.map { Self.around(p, outer, $0) } + turns.reversed().map { Self.around(p, inner, $0) }
        elements.append(SceneElement(role: role, anchor: anchor, primitive: .polygon(points, fill: fill), accessibilityLabel: spoken))
    }
    /// A straight bar between two points, for clock hands and ticks.
    mutating func bar(_ a: Point, _ b: Point, width: Double, fill: String, role: ComponentRole, spoken: String? = nil) {
        let dx = b.x - a.x, dy = b.y - a.y, length = (dx * dx + dy * dy).squareRoot()
        guard length > 0 else { return }
        let nx = -dy / length * width / 2, ny = dx / length * width / 2
        elements.append(SceneElement(role: role, primitive: .polygon([Point(x: a.x + nx, y: a.y + ny), Point(x: b.x + nx, y: b.y + ny), Point(x: b.x - nx, y: b.y - ny), Point(x: a.x - nx, y: a.y - ny)], fill: fill),
                                     accessibilityLabel: spoken))
    }
    mutating func disc(_ p: Point, _ radius: Double, fill: String, role: ComponentRole) {
        elements.append(SceneElement(role: role, primitive: .circle(x: p.x, y: p.y, radius: radius, fill: fill)))
    }

    // MARK: Highlights

    /// Checks that the content lies inside the figure and expands the ranges to its units.
    func ranged(_ content: PeriodContent, in units: [CivilDate]) throws -> Set<CivilDate> {
        let shown = Set(units)
        guard content.singles.isSubset(of: shown), shown.isSuperset(of: content.marks.keys), shown.isSuperset(of: content.lines.keys)
        else { throw GraphicsError.invalidAnchor }
        guard content.marks.values.allSatisfy({ $0.count <= f.layout.annotationCapacity }) else { throw GraphicsError.annotationOverflow }
        var out: Set<CivilDate> = []
        for range in content.ranges {
            guard shown.contains(range.first), shown.contains(range.last) else { throw GraphicsError.invalidAnchor }
            for unit in units where try range.contains(unit) { out.insert(unit) }
        }
        return out
    }
    /// One band for every run of neighbours in a row.
    mutating func bands(_ cells: [Rect], where member: (Int) -> Bool) {
        var i = 0
        while i < cells.count {
            guard member(i) else { i += 1; continue }
            let first = cells[i]
            var last = first
            i += 1
            while i < cells.count, member(i), cells[i].y == first.y { last = cells[i]; i += 1 }
            elements.append(c.surface(Rect(x: first.x, y: first.y, width: last.x + last.width - first.x, height: first.height), role: .highlightRange,
                                      fill: theme.accentSoft, stroke: theme.accent, radius: f.radius.small))
        }
    }
    mutating func single(_ box: Rect, anchor: CivilDate? = nil, spoken: String? = nil) {
        let k = f.space.xs / 2
        elements.append(SceneElement(role: .highlightSingle, anchor: anchor, primitive: .rect(Rect(x: box.x + k, y: box.y + k, width: box.width - 2 * k, height: box.height - 2 * k),
            fill: theme.accentSoft, stroke: theme.accent, strokeWidth: f.stroke.strong, radius: f.radius.small), accessibilityLabel: spoken))
    }
    static func two(_ value: Int) -> String { value < 10 ? "0\(value)" : "\(value)" }
    static func clock(_ minute: Int) -> String { two(minute / 60) + ":" + two(minute % 60) }
    static func inset(_ r: Rect, _ d: Double) -> Rect { Rect(x: r.x + d, y: r.y + d, width: r.width - 2 * d, height: r.height - 2 * d) }
}
