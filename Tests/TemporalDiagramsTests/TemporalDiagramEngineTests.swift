// SPDX-License-Identifier: Apache-2.0
import DiagramKit
import XCTest
import TemporalCore
import TemporalGraphics
import TemporalSVG
@testable import TemporalDiagrams

/// Deterministic metrics fixture only, as in TemporalGraphicsTests. Not a real font.
private struct FixtureMetrics: TextMeasurer, CapHeightMeasuring {
    func measure(_ text: String, style: TextStyle) -> TextMetrics {
        TextMetrics(width: Double(text.count) * style.size * 0.52, ascent: style.size * 0.78, descent: style.size * 0.22)
    }
    func capHeightPerEm(fontFamily: String) -> Double { 0.728 }
}

/// The line of Source Sans 3, the face of the default themes: 1.424 times the size, with air above and below the letters.
private struct TallMetrics: TextMeasurer, CapHeightMeasuring {
    func measure(_ text: String, style: TextStyle) -> TextMetrics {
        TextMetrics(width: Double(text.count) * style.size * 0.5, ascent: style.size * 1.024, descent: style.size * 0.4)
    }
    func capHeightPerEm(fontFamily: String) -> Double { 0.66 }
}

final class TemporalDiagramEngineTests: XCTestCase {
    private func request(_ source: String, appearance: DiagramAppearance = .light, chartSize: DiagramSize? = nil,
                         idPrefix: String? = nil) -> DiagramRequest {
        DiagramRequest(language: .temporal, source: source, appearance: appearance, chartSize: chartSize, idPrefix: idPrefix)
    }

    private func scene(_ source: String, appearance: DiagramAppearance = .light,
                       chartSize: DiagramSize? = nil) throws -> TemporalScene {
        try TemporalDiagramEngine.scene(for: request(source, appearance: appearance, chartSize: chartSize),
                                        measurer: FixtureMetrics(), finish: .plain)
    }

    private func diagnostic(_ source: String, chartSize: DiagramSize? = nil, idPrefix: String? = nil) -> DiagramError? {
        do {
            _ = try TemporalDiagramEngine.scene(for: request(source, chartSize: chartSize, idPrefix: idPrefix),
                                                measurer: FixtureMetrics(), finish: .plain)
            return nil
        } catch {
            return error
        }
    }

    private func roles(_ scene: TemporalScene, _ role: ComponentRole) -> Int {
        scene.elements.filter { $0.role == role }.count
    }

    // MARK: Registration

    @MainActor
    func testDescriptorAndRegistry() throws {
        let descriptor = TemporalDiagramEngine.descriptor
        XCTAssertEqual(descriptor.language.id, "temporal")
        XCTAssertEqual(descriptor.fenceNames, ["temporal"])
        XCTAssertEqual(descriptor.fileExtensions, ["temporal.json"])
        XCTAssertEqual(descriptor.sourceFormat, .json)
        XCTAssertEqual(descriptor.package, "Swift-Temporal-Graphics")
        XCTAssertTrue(descriptor.supportsDarkAppearance)
        let registry = try DiagramRegistry(TemporalDiagramEngine.registrations)
        XCTAssertEqual(registry.language(forFence: "temporal"), .temporal)
        XCTAssertEqual(registry.language(forFileName: "december.temporal.json"), .temporal)
        XCTAssertEqual(registry.language(forFileName: "DECEMBER.TEMPORAL.JSON"), .temporal)
        XCTAssertNil(registry.language(forFileName: "december.json"))
    }

    // MARK: The finish

    func testTheRefinedFinishIsTheDefault() throws {
        let request = request(#"{"profile": "calendar.month-grid", "period": "2026-12", "locale": "en_GB"}"#)
        let refined = try TemporalDiagramEngine.scene(for: request, measurer: FixtureMetrics(), finish: .refined)
        let plain = try TemporalDiagramEngine.scene(for: request, measurer: FixtureMetrics(), finish: .plain)
        let standard = SVGExporter.render(try TemporalDiagramEngine.scene(for: request, measurer: FixtureMetrics()))
        XCTAssertEqual(standard, SVGExporter.render(refined))
        XCTAssertNotEqual(standard, SVGExporter.render(plain))
    }

    // MARK: Every profile

    func testMonthProfilesFollowWeekRows() throws {
        let december = try scene(#"{"profile": "calendar.month-grid", "period": "2026-12"}"#)
        XCTAssertEqual(december.size, Size(width: 800, height: 480))
        XCTAssertEqual(roles(december, .dayNumber), 31)
        let august = try scene(#"{"profile": "calendar.month-grid", "period": "2020-08"}"#)
        XCTAssertEqual(august.size, Size(width: 800, height: 560))
        let folio = try scene(#"""
            {"profile": "calendar.month-folio", "period": "2020-08",
             "content": {"2020-08-04": ["Museum"], "2020-08-31": ["Exhibition", "opening"]}}
            """#)
        XCTAssertEqual(folio.size, Size(width: 800, height: 672))
        XCTAssertEqual(roles(folio, .contentBody), 3)
    }

    func testFacetProfiles() throws {
        let multi = try scene(#"{"profile": "calendar.multi-month", "period": {"first": "2026-11", "last": "2027-02"}}"#)
        XCTAssertEqual(roles(multi, .facetTitle), 4)
        XCTAssertEqual(multi.size, Size(width: 900, height: 680))
        let quarter = try scene(#"{"profile": "calendar.quarter", "period": "2026-Q4", "theme": "botanical"}"#)
        XCTAssertEqual(quarter.title, "Q4 2026")
        XCTAssertEqual(quarter.size, Size(width: 900, height: 410))
        let half = try scene(#"{"profile": "calendar.half-year", "period": "2026-H2"}"#)
        XCTAssertEqual(roles(half, .facetTitle), 6)
        let year = try scene(#"{"profile": "calendar.year", "period": "2027", "locale": "de_DE"}"#)
        XCTAssertEqual(roles(year, .facetTitle), 12)
        XCTAssertEqual(year.size, Size(width: 900, height: 1200))
    }

    func testFiscalPeriods() throws {
        let quarter = try scene(#"""
            {"profile": "calendar.quarter", "locale": "en_GB",
             "period": {"startMonth": 4, "fiscalYear": 2024, "quarter": 4}}
            """#)
        XCTAssertEqual(quarter.title, "FY 2024 / Q4")
        XCTAssertEqual(quarter.fiscalIdentity?.period.fiscalYear.startYear, 2023)
        let year = try scene(#"""
            {"profile": "calendar.year", "period": {"startMonth": 10, "fiscalYear": 2026, "naming": "startYear"}}
            """#)
        XCTAssertEqual(year.title, "FY 2026")
        XCTAssertEqual(year.fiscalIdentity?.naming, .startYear)
        let half = try scene(#"{"profile": "calendar.half-year", "period": {"startMonth": 7, "fiscalYear": 2027, "half": 2}}"#)
        XCTAssertEqual(half.title, "FY 2027 / H2")
    }

    func testDayAndWeekProfiles() throws {
        let card = try scene(#"{"profile": "calendar.day-card", "period": "2024-02-29", "locale": "fr_FR"}"#)
        XCTAssertEqual(card.size, Size(width: 480, height: 440))
        let folio = try scene(#"""
            {"profile": "calendar.day-folio", "period": "2026-12-16",
             "content": {"2026-12-16": ["Winter exhibition", "Opening", "Gallery notes"]}}
            """#)
        XCTAssertEqual(roles(folio, .contentBody), 3)
        let iso = try scene(#"{"profile": "calendar.week-grid", "period": "2020-W53", "locale": "en_GB"}"#)
        XCTAssertEqual(roles(iso, .weekIdentity), 1)
        let display = try scene(#"""
            {"profile": "calendar.week-strip", "period": {"weekContaining": "2027-01-01"},
             "orientation": "vertical", "firstWeekday": "sunday"}
            """#)
        XCTAssertEqual(display.size, Size(width: 650, height: 1350))
        XCTAssertEqual(roles(display, .weekIdentity), 0)
        XCTAssertEqual(roles(display, .dayNumber), 7)
    }

    // MARK: Modes, theme and size

    func testHighlightAndAnnotations() throws {
        let highlight = try scene(#"""
            {"profile": "calendar.month-grid", "period": "2026-12",
             "highlight": {"days": ["2026-12-16"], "ranges": [["2026-12-07", "2026-12-09"], ["2026-12-24", "2026-12-26"]]}}
            """#)
        XCTAssertEqual(roles(highlight, .highlightSingle), 1)
        XCTAssertEqual(roles(highlight, .highlightRange), 2)
        let marks = try scene(#"""
            {"profile": "calendar.week-strip", "period": "2026-W51",
             "annotations": {"2026-12-14": ["accent"], "2026-12-17": ["accent", "warm", "secondary"]}}
            """#)
        XCTAssertEqual(roles(marks, .annotationDot), 2)
        XCTAssertEqual(roles(marks, .annotationGlyph), 2)
    }

    func testAppearanceThemeAndSize() throws {
        func paper(_ scene: TemporalScene) -> String? {
            guard case let .rect(_, fill, _, _, _) = scene.elements[0].primitive else { return nil }
            return fill
        }
        let source = #"{"profile": "calendar.month-grid", "period": "2026-12"}"#
        XCTAssertEqual(paper(try scene(source)), "#F7F2E8")                       // editorial
        XCTAssertEqual(paper(try scene(source, appearance: .dark)), "#222D36")    // midnight
        let fixed = #"{"profile": "calendar.month-grid", "period": "2026-12", "theme": "modernist"}"#
        XCTAssertEqual(paper(try scene(fixed, appearance: .dark)), paper(try scene(fixed)))
        XCTAssertEqual(try scene(source, chartSize: DiagramSize(width: 1000, height: 600)).size, Size(width: 1000, height: 600))
        let sized = #"{"profile": "calendar.month-grid", "period": "2026-12", "size": {"width": 900, "height": 520}}"#
        XCTAssertEqual(try scene(sized, chartSize: DiagramSize(width: 1000, height: 600)).size, Size(width: 900, height: 520))
    }

    // MARK: Rejections

    func testRejectionsNamePointers() {
        let cases: [(String, String)] = [
            ("not json", "not valid JSON"),
            (#"{"period": "2026-12"}"#, "missing key profile"),
            (#"{"profile": "calendar.gantt", "period": "2026-12"}"#, "at /profile"),
            (#"{"profile": "calendar.month-grid", "period": "2026-12", "colour": "red"}"#, "unknown key at /colour"),
            (#"{"profile": "calendar.month-grid", "period": "2026-13"}"#, "at /period"),
            (#"{"profile": "calendar.month-grid", "period": "2026-12", "locale": "ja_JP"}"#, "at /locale"),
            (#"{"profile": "calendar.month-grid", "period": "2026-12", "content": {"2026-12-01": ["x"]}}"#, "at /content"),
            (#"{"profile": "calendar.month-grid", "period": "2026-12", "orientation": "vertical"}"#, "at /orientation"),
            (#"{"profile": "calendar.month-grid", "period": "2026-12", "highlight": {"days": ["2026-11-30"]}}"#, "outside the calendar"),
            (#"{"profile": "calendar.month-grid", "period": "2026-12", "highlight": {}, "annotations": {}}"#, "exclude each other"),
            (#"{"profile": "calendar.month-grid", "period": "2026-12", "annotations": {"2026-12-01": []}}"#, "/annotations/2026-12-01"),
            (#"{"profile": "calendar.month-grid", "period": "2026-12", "size": {"width": 80, "height": 60}}"#, "too small"),
            (#"{"profile": "calendar.month-grid", "period": "2026-12", "size": {"width": true, "height": 60}}"#, "/size/width"),
            (#"{"profile": "calendar.multi-month", "period": {"first": "2026-01", "last": "2027-06"}}"#, "2 to 12 months"),
            (#"{"profile": "calendar.quarter", "period": {"startMonth": 13, "fiscalYear": 2024, "quarter": 1}}"#, "/period/startMonth"),
            (#"{"profile": "calendar.year", "period": {"startMonth": 4, "fiscalYear": 2024, "quarter": 1}}"#, "/period/quarter"),
            (#"{"profile": "calendar.week-grid", "period": "2025-W53"}"#, "at /period"),
            (#"{"profile": "calendar.week-grid", "period": "2026-W51", "content": {"2026-12-14": ["a", "b", "c"]}}"#, "1 to 2 lines"),
            (#"{"profile": "calendar.day-folio", "period": "2026-12-16", "content": {"2026-12-16": ["a\nb"]}}"#, "line breaks"),
        ]
        for (source, expected) in cases {
            guard case .parse(let diagnostic) = diagnostic(source) else {
                XCTFail("expected a parse error for \(source)"); continue
            }
            XCTAssertTrue(diagnostic.message.contains(expected), "\(diagnostic.message) does not mention \(expected)")
        }
    }

    func testRequestOptions() {
        let source = #"{"profile": "calendar.month-grid", "period": "2026-12"}"#
        guard case .invalidOptions = diagnostic(source, idPrefix: "1bad") else { return XCTFail("idPrefix") }
        XCTAssertNil(diagnostic(source, idPrefix: "cal-1"))
        guard case .invalidOptions = diagnostic(source, chartSize: DiagramSize(width: 0, height: 100)) else {
            return XCTFail("chartSize")
        }
        let long = #"{"profile": "calendar.month-grid", "period": "2026-12", "description": ""# + String(repeating: "x", count: 70_000) + #""}"#
        XCTAssertEqual(diagnostic(long), .tooLong(limit: TemporalDiagramEngine.maximumSourceLength))
        do {
            _ = try TemporalDiagramEngine.scene(for: DiagramRequest(language: .mermaid, source: source), measurer: FixtureMetrics(), finish: .plain)
            XCTFail("expected unsupportedLanguage")
        } catch {
            XCTAssertEqual(error, .unsupportedLanguage(.mermaid))
        }
    }

    /// Every document in Examples/Temporal lays out, and its profile is the one its file name says.
    func testExamples() throws {
        let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Examples/Temporal")
        let names = try FileManager.default.contentsOfDirectory(atPath: directory.path)
            .filter { $0.hasSuffix(".temporal.json") }.sorted()
        XCTAssertEqual(names.count, 33)
        for name in names {
            let source = try String(contentsOf: directory.appendingPathComponent(name), encoding: .utf8)
            let spec = try TemporalDiagramSpec(json: source)
            XCTAssertTrue(spec.profile.rawValue.replacingOccurrences(of: ".", with: "-").hasSuffix(name.replacingOccurrences(of: ".temporal.json", with: ""))
                          || name.hasPrefix("fiscal"), name)
            XCTAssertNoThrow(try scene(source), name)
            XCTAssertNoThrow(try TemporalDiagramEngine.scene(for: request(source), measurer: TallMetrics()), name)
            #if canImport(CoreText) && canImport(CryptoKit)
            // With the pinned faces: the outlined SVG and the PDF page.
            switch TemporalDiagramEngine.artwork(for: request(source)) {
            case .success(let artwork):
                XCTAssertTrue(artwork.pdf.starts(with: Data("%PDF".utf8)), name)
                XCTAssertGreaterThan(artwork.svg?.count ?? 0, 1_000, name)
            case .failure(let error):
                XCTFail("\(name): \(error)")
            }
            #endif
        }
    }

    // MARK: TG10 sheets

    func testSheetMonthWithBandAndHighlight() throws {
        let source = #"""
        {"profile": "calendar.sheet-month", "period": "2027-03", "locale": "de_DE",
         "sheet": {"decoration": {"band": {"ratio": "3:1"}}}, "highlight": {"days": ["2027-03-20"]}}
        """#
        let spec = try TemporalDiagramSpec(json: source)
        XCTAssertEqual(spec.sheet?.monthPreset.id, "month-compact")
        XCTAssertEqual(spec.sheet?.monthPreset.decoration.band?.ratio, 3)
        XCTAssertEqual(spec.sheet?.emphasizedWeekdays, [.sunday])
        let drawn = try scene(source)
        XCTAssertEqual(drawn.size.width, 420)
        XCTAssertEqual(roles(drawn, .imageZone), 1)
        XCTAssertEqual(roles(drawn, .highlightSingle), 1)
        XCTAssertEqual(roles(drawn, .dayNumber), 31)
    }

    func testSheetYearOnSheetAndScroll() throws {
        let print = try scene(#"""
        {"profile": "calendar.sheet-year", "period": "2027", "locale": "de_DE",
         "sheet": {"preset": "year-print", "decoration": {"band": {"ratio": 4}}}}
        """#)
        XCTAssertEqual(print.size.width, 841.89)
        XCTAssertEqual(print.size.height, 1190.55)
        XCTAssertEqual(roles(print, .facetTitle), 12)
        XCTAssertEqual(roles(print, .dayNumber), 365)
        let scroll = try scene(#"""
        {"profile": "calendar.sheet-year", "period": "2028", "size": {"width": 375, "height": 600},
         "sheet": {"layout": "scroll", "columns": [1, 2]}}
        """#)
        XCTAssertEqual(scroll.size.width, 375)
        XCTAssertNotEqual(scroll.size.height, 600)
        XCTAssertEqual(roles(scroll, .dayNumber), 366)
    }

    func testSheetHolidaysAndAnnotations() throws {
        let month = try scene(#"""
        {"profile": "calendar.sheet-month", "period": "2027-05", "locale": "de_DE", "size": {"width": 420, "height": 600},
         "sheet": {"holidays": "de-national"}, "annotations": {"2027-05-12": ["accent", "secondary"]}}
        """#)
        // 1 May, Ascension 6 May, Whit Monday 17 May: warm numbers with names, and a legend below the grid.
        let named = month.elements.filter { $0.role == .dayNumber && $0.accessibilityLabel != nil }
        XCTAssertEqual(named.count, 3)
        XCTAssertEqual(roles(month, .contentBody), 3)
        XCTAssertEqual(roles(month, .annotationDot) + roles(month, .annotationGlyph), 2)
        let noNames = try scene(#"""
        {"profile": "calendar.sheet-month", "period": "2027-05", "sheet": {"holidays": "de-national", "holidayNames": false}}
        """#)
        XCTAssertEqual(roles(noNames, .contentBody), 0)
        let year = try scene(#"""
        {"profile": "calendar.sheet-year", "period": "2027", "sheet": {"holidays": "de-by-statewide"}}
        """#)
        XCTAssertEqual(year.elements.filter { $0.role == .dayNumber && $0.accessibilityLabel != nil }.count, 12)
    }

    func testSheetListFallbackAndExtent() throws {
        // The list directly, and the list as the end of the fallback chain.
        let list = try scene(#"""
        {"profile": "calendar.sheet-month", "period": "2026-12", "size": {"width": 160, "height": 640},
         "sheet": {"preset": "month-list", "holidays": "de-national"}}
        """#)
        XCTAssertEqual(roles(list, .dayNumber), 31)
        XCTAssertEqual(roles(list, .weekdayLabel), 31)
        let chained = try scene(#"""
        {"profile": "calendar.sheet-month", "period": "2026-12", "size": {"width": 148, "height": 160},
         "sheet": {"fallback": "chain"}}
        """#)
        XCTAssertEqual(roles(chained, .weekdayLabel), 31)
        // Width only: the height follows from the content.
        let flexible = try scene(#"""
        {"profile": "calendar.sheet-month", "period": "2026-12", "sheet": {"extent": {"width": 375}, "verticalAlign": "optical"}}
        """#)
        XCTAssertEqual(flexible.size.width, 375)
        XCTAssertLessThan(flexible.size.height, 375)
    }

    func testSheetFolioEntries() throws {
        let folio = try scene(#"""
        {"profile": "calendar.sheet-month", "period": "2027-03", "size": {"width": 900, "height": 640},
         "sheet": {"preset": "month-generous"},
         "content": {"2027-03-04": ["Zahnarzt 9:30"], "2027-03-19": ["Abgabe Bericht", "Team 14 Uhr"]}}
        """#)
        XCTAssertEqual(roles(folio, .contentBody), 3)
    }

    func testDayAndWeekSheets() throws {
        let card = try scene(#"""
        {"profile": "calendar.sheet-day", "period": "2026-12-24", "locale": "de_DE", "sheet": {"holidays": "de-national"}}
        """#)
        XCTAssertEqual(roles(card, .dayNumber), 1)
        let folio = try scene(#"""
        {"profile": "calendar.sheet-day", "period": "2026-12-21", "locale": "de_DE", "sheet": {"preset": "day-folio"},
         "content": {"2026-12-21": ["9:00 Team-Runde", "Paket abholen"]}}
        """#)
        XCTAssertEqual(roles(folio, .contentBody), 3)
        let grid = try scene(#"""
        {"profile": "calendar.sheet-week", "period": "2026-W51", "locale": "de_DE", "sheet": {"medium": {"print": 0.5}},
         "content": {"2026-12-17": ["19:00 Elternabend"]}}
        """#)
        XCTAssertEqual(roles(grid, .dayNumber), 7)
        XCTAssertEqual(roles(grid, .weekIdentity), 1)
        let strip = try scene(#"""
        {"profile": "calendar.sheet-week", "period": {"weekContaining": "2026-12-23"}, "locale": "de_DE",
         "sheet": {"preset": "week-strip", "arrangement": "horizontal", "holidays": "de-national"}}
        """#)
        XCTAssertEqual(roles(strip, .dayNumber), 7)
        // A narrow grid follows the chain into the vertical strip on request.
        let chained = try scene(#"""
        {"profile": "calendar.sheet-week", "period": "2026-W51", "size": {"width": 200, "height": 600}, "sheet": {"fallback": "chain"}}
        """#)
        XCTAssertEqual(roles(chained, .dayNumber), 7)
    }

    func testSheetRejectionsNamePointers() {
        func message(_ source: String) -> String? {
            guard case .parse(let diagnostic)? = diagnostic(source) else { return nil }
            return diagnostic.message
        }
        XCTAssertEqual(message(#"{"profile": "calendar.month-grid", "period": "2026-12", "sheet": {}}"#),
                       "only sheet profiles have sheet options at /sheet")
        XCTAssertEqual(message(#"{"profile": "calendar.sheet-month", "period": "2026-12", "sheet": {"colour": 1}}"#),
                       "unknown key at /sheet/colour")
        XCTAssertEqual(message(#"{"profile": "calendar.sheet-month", "period": "2026-12", "sheet": {"decoration": {"band": {"ratio": "2:1"}}}}"#),
                       "the ratio must be one of 3:1, 4:1, 5:1, 7:1 at /sheet/decoration/band/ratio")
        XCTAssertEqual(message(#"{"profile": "calendar.sheet-month", "period": "2026-12", "sheet": {"layout": "scroll"}}"#),
                       "only calendar.sheet-year has a layout at /sheet/layout")
        XCTAssertEqual(message(#"{"profile": "calendar.sheet-year", "period": "2027-01"}"#),
                       "expected a year such as 2027 at /period")
        XCTAssertEqual(message(#"{"profile": "calendar.sheet-year", "period": "2027", "highlight": {"days": []}}"#),
                       "calendar.sheet-year carries no highlight yet at /highlight")
        XCTAssertEqual(message(#"{"profile": "calendar.sheet-month", "period": "2026-12", "content": {"2026-12-03": ["Zahnarzt"]}}"#),
                       "folio entries need the preset month-generous or wall-print at /content")
        XCTAssertEqual(message(#"{"profile": "calendar.sheet-month", "period": "2026-12", "size": {"width": 148, "height": 160}}"#)?
                        .hasSuffix("try the preset month-list, a larger size or \"fallback\": \"chain\" at /sheet"), true)
        XCTAssertEqual(message(#"{"profile": "calendar.sheet-month", "period": "2026-12", "sheet": {"extent": {"width": "content"}}}"#),
                       "at most one axis follows the content at /sheet/extent")
        XCTAssertEqual(message(#"{"profile": "calendar.sheet-month", "period": "2026-12", "sheet": {"extent": {"width": [400, 300, 500]}}}"#),
                       "an extent is 1 to 20000 pt with minimum ≤ ideal ≤ maximum at /sheet/extent/width")
        XCTAssertEqual(message(#"{"profile": "calendar.sheet-year", "period": "2027", "sheet": {"fallback": "chain"}}"#),
                       "only calendar.sheet-month and calendar.sheet-week have a fallback at /sheet/fallback")
        XCTAssertEqual(message(#"{"profile": "calendar.sheet-day", "period": "2026-12-24", "content": {"2026-12-24": ["x"]}}"#),
                       "day entries need the preset day-folio at /content")
        XCTAssertEqual(message(#"{"profile": "calendar.sheet-week", "period": "2026-W51", "sheet": {"arrangement": "beside"}}"#),
                       "arrangement of week-grid must be auto, 7x1, 4+3 at /sheet/arrangement")
        XCTAssertEqual(message(#"{"profile": "calendar.sheet-day", "period": "2026-12-24", "sheet": {"preset": "week-grid"}}"#),
                       "unknown preset week-grid; expected day-card or day-folio at /sheet/preset")
        XCTAssertEqual(message(#"{"profile": "calendar.sheet-week", "period": "2026-W51", "sheet": {"preset": "week-strip", "decoration": {"side": {}}}}"#),
                       "only the day card takes a side image at /sheet/decoration/side")
        XCTAssertEqual(message(#"{"profile": "calendar.sheet-week", "period": "2026-W51", "size": {"width": 200, "height": 600}}"#)?
                        .hasSuffix("try the preset week-strip, a larger size or \"fallback\": \"chain\" at /sheet"), true)
        XCTAssertEqual(message(#"{"profile": "calendar.sheet-month", "period": "2026-12", "sheet": {"verticalAlign": "middle"}}"#),
                       "verticalAlign must be top, optical or center at /sheet/verticalAlign")
        XCTAssertEqual(message(#"{"profile": "calendar.sheet-month", "period": "2026-12", "sheet": {"holidays": "de"}}"#)?
                        .hasPrefix("unknown holiday preset de; expected one of de-national"), true)
        XCTAssertEqual(message(#"{"profile": "calendar.sheet-month", "period": "2030-05", "sheet": {"holidays": "de-national"}}"#),
                       "the holiday presets cover 2024 to 2028 at /sheet/holidays")
        // Refusal: the document admits no compensation and the sheet is small.
        let refused = message(#"{"profile": "calendar.sheet-month", "period": "2026-12", "size": {"width": 200, "height": 200}, "sheet": {"fitting": "refuse"}}"#)
        XCTAssertTrue(refused?.hasPrefix("the sheet does not fit at a legible size; it needs compensation stage 1") == true, refused ?? "nil")
    }

    // MARK: Drawing

    @MainActor
    func testRenderThroughRegistry() async throws {
        let registry = try DiagramRegistry(TemporalDiagramEngine.registrations)
        let request = request(#"{"profile": "calendar.month-grid", "period": "2026-12", "locale": "de_DE"}"#)
        #if canImport(CoreText) && canImport(CryptoKit)
        let artwork = try await registry.render(request)
        XCTAssertEqual(artwork.language, .temporal)
        // Without a size the page is 640 points wide and ends below the last week.
        XCTAssertEqual(artwork.width, 640)
        XCTAssertEqual(artwork.height, 392)
        XCTAssertEqual(artwork.engineVersion, TemporalDiagramEngine.engineVersion)
        XCTAssertTrue(artwork.pdf.starts(with: Data("%PDF".utf8)))
        let svg = try XCTUnwrap(artwork.svg)
        XCTAssertTrue(svg.contains("data-date=\"2026-12-16\""))
        XCTAssertTrue(svg.contains("aria-label=\"Dezember 2026\""))
        XCTAssertFalse(svg.contains("<text"))
        // Rejected sources are cached; the second render does not draw.
        let bad = self.request(#"{"profile": "calendar.month-grid"}"#)
        do { _ = try await registry.render(bad); XCTFail("expected a parse error") } catch let error as DiagramError {
            guard case .parse = error else { return XCTFail("\(error)") }
        }
        XCTAssertNotNil(registry.cached(bad))
        #else
        do {
            _ = try await registry.render(request)
            XCTFail("drawing needs CoreText")
        } catch let error as DiagramError {
            XCTAssertTrue(error.isTransient)
        }
        #endif
    }
}
