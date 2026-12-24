// SPDX-License-Identifier: Apache-2.0
import DiagramKit
import XCTest
import TemporalCore
import TemporalGraphics
@testable import TemporalDiagrams

/// Deterministic metrics fixture only. Not a real font.
private struct FixtureMetrics: TextMeasurer {
    func measure(_ text: String, style: TextStyle) -> TextMetrics {
        TextMetrics(width: Double(text.count) * style.size * 0.52, ascent: style.size * 0.78, descent: style.size * 0.22)
    }
}

/// The twenty TG12 profiles: what they draw, and what they refuse.
final class TemporalFigureTests: XCTestCase {
    private func scene(_ source: String) throws -> TemporalScene {
        try TemporalDiagramEngine.scene(for: DiagramRequest(language: .temporal, source: source), measurer: FixtureMetrics())
    }
    private func message(_ source: String) -> String {
        do { _ = try scene(source); return "accepted" } catch { return "\(error)" }
    }
    private func texts(_ scene: TemporalScene, _ role: ComponentRole) -> [String] {
        scene.elements.compactMap { if $0.role == role, case let .text(value, _, _, _) = $0.primitive { value } else { nil } }
    }
    private func count(_ scene: TemporalScene, _ role: ComponentRole) -> Int { scene.elements.filter { $0.role == role }.count }
    private func box(_ element: SceneElement) -> Rect? { if case let .rect(rect, _, _, _, _) = element.primitive { rect } else { nil } }
    private func points(_ element: SceneElement) -> [Point] { if case let .polygon(points, _) = element.primitive { points } else { [] } }

    // MARK: Long periods

    func testContinuousWeeksRunThroughTheYear() throws {
        let scene = try scene(#"{"profile": "calendar.continuous-week-grid", "period": {"first": "2026-12-28", "last": "2027-01-10"}, "firstWeekday": "monday"}"#)
        XCTAssertEqual(texts(scene, .dayNumber), (28...31).map(String.init) + (1...10).map(String.init))
        XCTAssertEqual(texts(scene, .dateMonthLabel), ["Dec", "Jan"])
        XCTAssertGreaterThan(count(scene, .monthContour), 0)
    }
    func testEveryDayOfAYearHasOnePlace() throws {
        for (profile, year, days) in [("year-week-grid", 2026, 365), ("year-week-grid", 2028, 366), ("year-day-matrix", 2028, 366)] {
            let scene = try scene(#"{"profile": "calendar.\#(profile)", "period": "\#(year)"}"#)
            let cells = scene.elements.filter { $0.role == .cellSurface }
            XCTAssertEqual(cells.count, days, profile)
            XCTAssertEqual(Set(cells.compactMap(\.anchor)).count, days, profile)
            XCTAssertEqual(Set(cells.compactMap(box).map { "\($0.x) \($0.y)" }).count, days, profile)
        }
        // A leap year that begins on the last day of the week needs 54 columns.
        XCTAssertNoThrow(try self.scene(#"{"profile": "calendar.year-week-grid", "period": "2000", "firstWeekday": "sunday"}"#))
        XCTAssertEqual(texts(try scene(#"{"profile": "calendar.multi-year", "period": {"first": "2025", "last": "2027"}}"#), .facetTitle), ["2025", "2026", "2027"])
        XCTAssertTrue(message(#"{"profile": "calendar.multi-year", "period": {"first": "2025", "last": "2033"}}"#).contains("2 to 6 years"))
    }
    func testUnitsFollowTheFormatOfThePeriod() throws {
        func names(_ first: String, _ last: String) throws -> [String] {
            texts(try scene(#"{"profile": "calendar.period-strip", "period": {"first": "\#(first)", "last": "\#(last)"}}"#), .periodLabel)
        }
        XCTAssertEqual(try names("2026-W52", "2027-W01"), ["W52", "Dec 21", "W53", "Dec 28", "W01", "Jan 4"])
        XCTAssertEqual(try names("2026-11", "2027-01"), ["Nov", "2026", "Dec", "2026", "Jan", "2027"])
        XCTAssertEqual(try names("2026-Q4", "2027-Q1"), ["Q4 2026", "Oct–Dec", "Q1 2027", "Jan–Mar"])
        XCTAssertEqual(try names("2026", "2028"), ["2026", "2027", "2028"])
        XCTAssertTrue(message(#"{"profile": "calendar.period-strip", "period": {"first": "2026-11", "last": "2027"}}"#).contains("same unit"))
        XCTAssertTrue(message(#"{"profile": "calendar.period-grid", "period": {"first": "2026-12-01", "last": "2026-12-09"}}"#).contains("weeks, months"))
        // 2025 has 52 ISO weeks.
        XCTAssertTrue(message(#"{"profile": "calendar.period-strip", "period": "2025-W53"}"#).contains("/period"))
    }
    func testRangeIsOneBandPerRow() throws {
        let scene = try scene(#"{"profile": "calendar.period-grid", "period": {"first": "2026-01", "last": "2026-12"}, "highlight": {"units": ["2026-12"], "ranges": [["2026-03", "2026-06"]]}}"#)
        XCTAssertEqual(count(scene, .highlightRange), 2)
        XCTAssertEqual(count(scene, .highlightSingle), 1)
    }
    func testPanelsKeepAllLinesOrRefuse() throws {
        XCTAssertEqual(texts(try scene(#"{"profile": "calendar.period-panels", "period": {"first": "2026-Q1", "last": "2026-Q2"}, "content": {"2026-Q2": ["One", "Two"]}}"#), .contentBody), ["One", "Two"])
        let long = String(repeating: "many words ", count: 200)
        XCTAssertTrue(message(#"{"profile": "calendar.period-panels", "period": {"first": "2026-Q1", "last": "2026-Q2"}, "content": {"2026-Q2": ["\#(long)"]}}"#).contains("does not fit"))
        XCTAssertTrue(message(#"{"profile": "calendar.period-grid", "period": "2026-Q1", "content": {"2026-Q1": ["One"]}}"#).contains("calendar.period-grid has no content at /content"))
    }

    // MARK: Wheels

    /// The turn of a point around the centre of a wheel, clockwise from the top in degrees.
    private func turn(_ p: Point, _ c: Point) -> Double {
        let a = atan2(p.x - c.x, c.y - p.y) * 180 / .pi
        return a < 0 ? a + 360 : a
    }
    func testYearWheelAnglesFollowTheDays() throws {
        func starts(_ angle: String) throws -> [Double] {
            let scene = try scene(#"{"profile": "calendar.radial-year", "period": "2026", "angle": "\#(angle)"}"#)
            let sectors = scene.elements.filter { $0.role == .periodSector }.map(points)
            XCTAssertEqual(sectors.count, 12)
            let centre = Point(x: 450, y: try XCTUnwrap(sectors.first?.first).y)
            // The centre lies halfway between the top of January and the bottom of the ring.
            let all = sectors.flatMap { $0 }.map(\.y), middle = Point(x: centre.x, y: (all.min()! + all.max()!) / 2)
            return sectors.map { turn($0[0], middle) }
        }
        let days = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334].map { Double($0) / 365 * 360 }
        for (a, b) in zip(try starts("days"), days) { XCTAssertEqual(a, b, accuracy: 1) }
        for (i, a) in try starts("equal").enumerated() { XCTAssertEqual(a, Double(i) * 30, accuracy: 1) }
    }
    func testLayeredWheelNamesEveryIsoWeek() throws {
        // 2027 begins on a Friday: its first three days belong to week 53 and have no room for the number.
        XCTAssertEqual(texts(try scene(#"{"profile": "calendar.layered-year-wheel", "period": "2027"}"#), .weekIdentity), (1...52).map(String.init))
        XCTAssertEqual(texts(try scene(#"{"profile": "calendar.layered-year-wheel", "period": "2026"}"#), .weekIdentity), (1...53).map(String.init))
    }
    func testReferenceWeekHasNoDates() throws {
        let scene = try scene(#"{"profile": "calendar.radial-week", "period": "nominal", "locale": "de_DE"}"#)
        XCTAssertEqual(texts(scene, .weekdayLabel), ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"])
        XCTAssertTrue(scene.elements.allSatisfy { $0.anchor == nil })
        XCTAssertTrue(message(#"{"profile": "calendar.radial-week", "period": "nominal", "highlight": {"days": ["2026-12-16"]}}"#).contains("outside the calendar"))
    }

    // MARK: Hours

    func testHourGridsHaveNominalHours() throws {
        XCTAssertEqual(texts(try scene(#"{"profile": "calendar.day-hour-grid", "period": "2026-03-29"}"#), .hourLabel).count, 24)
        let week = try scene(#"{"profile": "calendar.week-hour-matrix", "period": "2026-W51", "highlight": {"hours": ["sunday 23"], "ranges": [["monday 09", "monday 12"]]}}"#)
        XCTAssertEqual(count(week, .cellSurface), 168 - 5)
        XCTAssertEqual(count(week, .highlightRange), 1)
        XCTAssertTrue(message(#"{"profile": "calendar.week-hour-matrix", "period": "nominal", "highlight": {"ranges": [["monday 22", "tuesday 03"]]}}"#).contains("/highlight/ranges/0"))
        XCTAssertTrue(message(#"{"profile": "calendar.day-hour-grid", "period": "nominal", "annotations": {"24": ["accent"]}}"#).contains("/annotations/24"))
    }
    func testOverlappingEntriesStandSideBySide() throws {
        func entries(_ list: [String]) throws -> [String: Rect] {
            let scene = try scene(#"{"profile": "calendar.day-agenda", "period": "nominal", "hours": ["08:00", "14:00"], "entries": [\#(list.joined(separator: ","))]}"#)
            return Dictionary(uniqueKeysWithValues: scene.elements.compactMap { element in
                guard element.role == .timedEntry, let label = element.accessibilityLabel, let rect = box(element) else { return nil }
                return (String(label.suffix(1)), rect)
            })
        }
        let list = [#"{"start": "09:00", "end": "11:00", "title": "A"}"#, #"{"start": "10:00", "end": "12:00", "title": "B"}"#,
                    #"{"start": "11:00", "end": "12:00", "title": "C"}"#, #"{"start": "12:00", "end": "13:00", "title": "D"}"#]
        let boxes = try entries(list)
        let (a, b, c, d) = try (XCTUnwrap(boxes["A"]), XCTUnwrap(boxes["B"]), XCTUnwrap(boxes["C"]), XCTUnwrap(boxes["D"]))
        XCTAssertLessThan(a.x + a.width, b.x)
        XCTAssertEqual(a.x, c.x)
        XCTAssertGreaterThan(d.width, 2 * a.width)
        XCTAssertEqual(a.height + 2, 2 * (c.height + 2), accuracy: 1e-6)
        // The order of the input changes nothing.
        let turned = try entries(list.reversed())
        XCTAssertEqual(turned["A"]?.x, a.x); XCTAssertEqual(turned["B"]?.x, b.x)
    }
    func testEntriesAreRefusedWithTheirPlace() {
        func agenda(_ entry: String, hours: String = "") -> String {
            message(#"{"profile": "calendar.day-agenda", "period": "2026-12-16", \#(hours) "entries": [\#(entry)]}"#)
        }
        XCTAssertTrue(agenda(#"{"start": "22:00", "end": "02:00", "title": "Night"}"#).contains("/entries/0/end"))
        XCTAssertTrue(agenda(#"{"start": "22:00", "title": "Night"}"#).contains("missing key end"))
        XCTAssertTrue(agenda(#"{"start": "9:00", "end": "10:00", "title": "Early"}"#).contains("/entries/0/start"))
        XCTAssertTrue(agenda(#"{"start": "07:00", "end": "10:00", "title": "Early"}"#, hours: #""hours": ["08:00", "18:00"],"#).contains("outside hours at /entries/0"))
        XCTAssertTrue(agenda(#"{"day": "2026-12-16", "start": "07:00", "end": "10:00", "title": "Early"}"#).contains("unknown key at /entries/0/day"))
        // Five minutes of a whole day are too low for a line of text.
        XCTAssertTrue(agenda(#"{"start": "08:00", "end": "08:05", "title": "Short"}"#, hours: #""hours": ["00:00", "24:00"],"#).contains("does not fit"))
        XCTAssertTrue(message(#"{"profile": "calendar.multi-day-agenda", "period": {"first": "2026-12-16", "last": "2026-12-17"}, "entries": [{"day": "2026-12-18", "start": "07:00", "end": "10:00", "title": "X"}]}"#).contains("/entries/0/day"))
    }
    func testTimetableShowsTheListedWeekdays() throws {
        let scene = try scene(#"{"profile": "calendar.week-timetable", "period": "2026-W51", "weekdays": ["friday", "monday"], "entries": [{"day": "friday", "start": "08:00", "end": "09:00", "title": "Late"}]}"#)
        XCTAssertEqual(texts(scene, .weekdayLabel), ["Mon 14", "Fri 18"])
        XCTAssertEqual(scene.elements.first { $0.role == .timedEntry }?.anchor, try CivilDate(calendarSystem: .gregorianISO, granule: .day(year: 2026, month: 12, day: 18)))
        XCTAssertTrue(message(#"{"profile": "calendar.week-timetable", "period": "nominal", "weekdays": ["monday"], "entries": [{"day": "friday", "start": "08:00", "end": "09:00", "title": "Late"}]}"#).contains("does not show"))
    }
    func testAgendaListIsSortedAndSkipsEmptyDays() throws {
        let scene = try scene(#"""
            {"profile": "calendar.agenda-list", "period": {"first": "2026-12-16", "last": "2026-12-18"}, "entries": [
              {"day": "2026-12-18", "start": "09:00", "end": "10:00", "title": "Last"}, {"day": "2026-12-16", "start": "13:00", "end": "14:00", "title": "Second"},
              {"day": "2026-12-16", "title": "First"}]}
            """#)
        XCTAssertEqual(texts(scene, .timedEntryText), ["First", "Second", "Last"])
        XCTAssertEqual(texts(scene, .weekdayLabel).count, 2)
    }

    // MARK: Clocks

    func testClocksKeepTheSuppliedPrecision() throws {
        func hands(_ time: String) throws -> Int { count(try scene(#"{"profile": "clock.analog", "time": "\#(time)"}"#), .clockHand) }
        // The hub counts as well: a sector, two hands, three hands.
        XCTAssertEqual(try hands("15"), 2); XCTAssertEqual(try hands("15:20"), 3); XCTAssertEqual(try hands("15:20:07"), 4)
        for time in ["09", "09:41", "09:41:30", "09:41:30.050", "23:59:59.000001"] {
            XCTAssertEqual(texts(try scene(#"{"profile": "clock.digital", "time": "\#(time)"}"#), .clockReading), [time])
        }
        for time in ["24:00", "9:41", "09:60", "09:41:60", "09:41:30.5", "09:41:"] { XCTAssertTrue(message(#"{"profile": "clock.digital", "time": "\#(time)"}"#).contains("/time"), time) }
    }
    func testDialSpansRunThroughMidnight() throws {
        let scene = try scene(#"{"profile": "clock.day-cycle", "spans": [{"start": "22:00", "end": "06:00", "label": "Sleep"}]}"#)
        let spans = scene.elements.filter { $0.role == .highlightRange && !points($0).isEmpty }
        XCTAssertEqual(spans.count, 1)
        XCTAssertEqual(points(spans[0]).count, 2 * (120 + 1), accuracy: 2)
        XCTAssertTrue(message(#"{"profile": "clock.day-cycle", "spans": [{"start": "22:00", "end": "06:00"}, {"start": "05:00", "end": "08:00"}]}"#).contains("/spans/1"))
        XCTAssertTrue(message(#"{"profile": "clock.day-cycle", "spans": [], "marks": []}"#).contains("exclude"))
    }

    // MARK: Documents

    func testKeysBelongToTheirProfiles() {
        XCTAssertTrue(message(#"{"profile": "calendar.month-grid", "period": "2026-12", "entries": []}"#).contains("calendar.month-grid has no entries at /entries"))
        XCTAssertTrue(message(#"{"profile": "clock.analog", "time": "09", "period": "2026"}"#).contains("clock.analog has no period"))
        XCTAssertTrue(message(#"{"profile": "clock.analog", "tiem": "09"}"#).contains("unknown key at /tiem"))
    }
    func testGeometryIsEqualInEveryTheme() throws {
        func shape(_ scene: TemporalScene) -> [String] {
            scene.elements.map { element in
                switch element.primitive {
                case let .rect(rect, _, _, width, radius): "\(element.role) \(rect) \(width) \(radius)"
                case let .text(value, x, baseline, style): "\(element.role) \(value) \(x) \(baseline) \(style.size)"
                case let .circle(x, y, radius, _): "\(element.role) \(x) \(y) \(radius)"
                case let .polygon(points, _): "\(element.role) \(points)"
                default: "\(element.role)"
                }
            }
        }
        for document in [#""profile": "calendar.layered-year-wheel", "period": "2026""#, #""profile": "calendar.radial-week", "period": "2026-W51""#, #""profile": "clock.analog", "time": "10:09""#] {
            let all = try ["editorial", "modernist", "botanical", "midnight", "monochrome"].map { try shape(scene("{\(document), \"theme\": \"\($0)\"}")) }
            XCTAssertEqual(Set(all).count, 1)
        }
    }
}

private func XCTAssertEqual(_ a: Int, _ b: Int, accuracy: Int, file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertLessThanOrEqual(abs(a - b), accuracy, file: file, line: line)
}
