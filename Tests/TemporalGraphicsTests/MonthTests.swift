import XCTest
import TemporalCore
import TemporalFoundation
import TemporalDesign
import TemporalGraphics
import TemporalSVG

/// Deterministic metrics fixture only. Not a real font or raster goldens.
private struct FixtureMetrics: TextMeasurer {
    func measure(_ text: String,style: TextStyle) -> TextMetrics {
        TextMetrics(width:Double(text.count)*style.size*0.52,ascent:style.size*0.78,descent:style.size*0.22)
    }
}
final class MonthTests: XCTestCase {
    private func date(_ granule: DateGranule) throws -> CivilDate {
        try CivilDate(calendarSystem:.gregorianISO,granule:granule)
    }
    private func projection(year: Int = 2026,month: Int = 12) throws -> MonthProjection {
        try MonthProjection(month:date(.month(year:year,month:month)),
                            bridge:CalendarBridge(localeIdentifier:"en_US",displayFirstWeekday:.monday))
    }
    func testProjectionPaddingAndDateIdentity() throws {
        let p = try projection()
        XCTAssertEqual(p.rows,5)
        XCTAssertEqual(p.cells.first,.padding)
        XCTAssertEqual(p.cells[1],.day(try date(.day(year:2026,month:12,day:1))))
        XCTAssertEqual(p.cells.last,.padding)
        XCTAssertEqual(try projection(year:2021,month:2).rows,4)
        XCTAssertEqual(try projection(year:2020,month:8).rows,6)
    }
    private func labels(_ scene: TemporalScene) -> [String] {
        scene.elements.compactMap {
            guard $0.role == .dayNumber, case let .text(value,x,y,_) = $0.primitive else { return nil }
            return "\(value):\(x):\(y)"
        }
    }
    func testFourModesAndFiveThemes() throws {
        let p = try projection()
        let renderer = MonthRenderer(tokens:try DesignTokens.atlas(),measurer:FixtureMetrics())
        let day = try date(.day(year:2026,month:12,day:6))
        let end = try date(.day(year:2026,month:12,day:9))
        let range = try CivilDateRange(first:day,last:end)
        let size = Size(width:1000,height:800)
        let base = try renderer.scene(projection:p,profile:.folio,mode:.structure,theme:.editorial,size:size)
        XCTAssertEqual(labels(base).count,31)
        XCTAssertFalse(base.elements.contains { $0.role == .highlightSingle || $0.role == .annotationDot || $0.role == .contentBody })
        XCTAssertTrue(base.elements.filter{$0.role == .emptyPadding}.allSatisfy{$0.anchor == nil})
        for theme in ThemeName.allCases {
            let highlighted = try renderer.scene(projection:p,profile:.folio,mode:.highlight(days:[day],ranges:[range]),theme:theme,size:size)
            XCTAssertEqual(labels(highlighted),labels(base))
            XCTAssertEqual(highlighted.elements.filter{$0.role == .highlightRange}.count,2)
            let annotated = try renderer.scene(projection:p,profile:.folio,mode:.annotation([day:[.accent,.warm,.secondary]]),theme:theme,size:size)
            XCTAssertEqual(labels(annotated),labels(base))
            XCTAssertEqual(annotated.elements.filter{$0.role == .annotationDot || $0.role == .annotationGlyph}.count,3)
            let content = try renderer.scene(projection:p,profile:.folio,mode:.content([day:"A&B <C>"]),theme:theme,size:size)
            XCTAssertEqual(labels(content),labels(base))
            let svg = SVGExporter.render(content)
            XCTAssertTrue(svg.contains("A&amp;B &lt;C&gt;"))
            XCTAssertTrue(svg.contains("data-date=\"2026-12-06\""))
            XCTAssertFalse(svg.contains("<script"))
            XCTAssertEqual(svg,SVGExporter.render(content))
        }
    }
    func testRejectsUnadmittedModeAndOverflow() throws {
        let p = try projection()
        let renderer = MonthRenderer(tokens:try DesignTokens.atlas(),measurer:FixtureMetrics())
        let d = try date(.day(year:2026,month:12,day:1))
        let size = Size(width:1000,height:800)
        XCTAssertThrowsError(try renderer.scene(projection:p,profile:.grid,mode:.content([d:"A"]),theme:.editorial,size:size))
        XCTAssertThrowsError(try renderer.scene(projection:p,profile:.grid,mode:.annotation([d:[.accent,.accent,.accent,.accent]]),theme:.editorial,size:size))
        XCTAssertThrowsError(try renderer.scene(projection:p,profile:.folio,mode:.content([d:String(repeating:"A",count:200)]),theme:.editorial,size:size))
        XCTAssertThrowsError(try renderer.scene(projection:p,profile:.grid,mode:.structure,theme:.editorial,size:Size(width:.infinity,height:800)))
        XCTAssertThrowsError(try renderer.scene(projection:p,profile:.grid,mode:.structure,theme:.editorial,size:Size(width:100,height:100)))
    }
}
