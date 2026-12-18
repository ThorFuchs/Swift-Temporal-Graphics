import XCTest
import TemporalCore
import TemporalFoundation
import TemporalDesign
import TemporalGraphics
import TemporalSVG
@testable import TemporalCalendarPresets

private struct PresetMetrics: TextMeasurer {
    func measure(_ text: String, style: TextStyle) -> TextMetrics {
        TextMetrics(width: Double(text.count)*style.size*0.52, ascent: style.size*0.78, descent: style.size*0.22)
    }
}
final class CalendarPresetTests: XCTestCase {
    private func day(_ m: Int, _ d: Int, year: Int = 2027) throws -> CivilDate {
        try CivilDate(calendarSystem: .gregorianISO, granule: .day(year: year, month: m, day: d))
    }
    func testCoverageAndSubstitutes() throws {
        let c = try CalendarPresetCatalog.bundled()
        XCTAssertEqual(c.year, 2027)
        XCTAssertEqual(c.presets.map(\.events.count), [9,12,8,9,10])
        let de = try c.preset("de-national")
        let by = try c.preset("de-by-statewide")
        XCTAssertTrue(Set(de.events).isSubset(of: Set(by.events)))
        XCTAssertFalse(by.events.contains { $0.id == "assumption" || $0.id == "augsburg-peace" })
        let gb = try c.preset("gb-england-wales")
        let christmas = try XCTUnwrap(gb.events.first { $0.id == "christmas" })
        XCTAssertEqual(christmas.day, try day(12,27))
        XCTAssertEqual(christmas.nominalDay, try day(12,25))
        XCTAssertEqual(christmas.occurrence, .substitute)
        XCTAssertThrowsError(try c.preset("GB")) { XCTAssertEqual($0 as? CalendarPresetError,.unknownPreset) }
        let missing = try CivilDateRange(first: day(1,1,year:2028), last: day(12,31,year:2028))
        XCTAssertThrowsError(try gb.events(in: missing)) { XCTAssertEqual($0 as? CalendarPresetError,.outsideCoverage) }
    }
    func testExistingMonthRendererConsumesPresetWithoutGeometryChange() throws {
        let c = try CalendarPresetCatalog.bundled()
        let gb = try c.preset("gb-england-wales")
        let range = try CivilDateRange(first: day(12,1), last: day(12,31))
        let entries = try gb.annotations(in: range)
        XCTAssertEqual(Set(entries.keys), Set([try day(12,27),try day(12,28)]))
        let p = try MonthProjection(month: CivilDate(calendarSystem:.gregorianISO,granule:.month(year:2027,month:12)),
            bridge: CalendarBridge(localeIdentifier:"en_GB", displayFirstWeekday:.monday))
        let renderer = MonthRenderer(tokens: try DesignTokens.atlas(), measurer: PresetMetrics())
        let size = Size(width:1000,height:800)
        for theme in ThemeName.allCases {
            let pure = try renderer.scene(projection:p,profile:.grid,mode:.structure,theme:theme,size:size)
            let marks = entries.mapValues { $0.map { _ in AnnotationMark.accent } }
            let annotated = try renderer.scene(projection:p,profile:.grid,mode:.annotation(marks),theme:theme,size:size)
            func labels(_ scene: TemporalScene) -> [String] {
                scene.elements.compactMap {
                    guard $0.role == .dayNumber, case let .text(value,x,y,_) = $0.primitive else { return nil }
                    return "\(value):\(x):\(y)"
                }
            }
            XCTAssertEqual(labels(pure), labels(annotated))
            XCTAssertEqual(annotated.elements.filter { $0.role == .annotationDot || $0.role == .annotationGlyph }.count,2)
            XCTAssertTrue(SVGExporter.render(annotated).contains("data-date=\"2027-12-27\""))
        }
    }
    func testMalformedSnapshotRefused() throws {
        let json = #"{"schemaVersion":1,"year":2027,"revision":"test","asOf":"2026-12-16","presets":[]}"#
        XCTAssertThrowsError(try CalendarPresetCatalog.decode(Data(json.utf8)))
    }
}
