import XCTest
import TemporalCore
import TemporalFoundation
import TemporalDesign
import TemporalGraphics
import TemporalSVG

private struct FacetFixtureMetrics: TextMeasurer {
    func measure(_ text: String,style: TextStyle) -> TextMetrics {
        TextMetrics(width:Double(text.count)*style.size*0.52,ascent:style.size*0.78,descent:style.size*0.22)
    }
}
final class MonthFacetTests: XCTestCase {
    private let bridge = CalendarBridge(localeIdentifier:"en_US",displayFirstWeekday:.monday)
    private func date(_ granule: DateGranule) throws -> CivilDate {
        try CivilDate(calendarSystem:.gregorianISO,granule:granule)
    }
    private func projection(_ period: MonthFacetPeriod) throws -> MonthFacetProjection {
        try MonthFacetProjection(period:period,bridge:bridge,mutedWeekdays:[.saturday,.sunday])
    }
    private func range(_ y: Int,_ m: Int,_ y2: Int,_ m2: Int) throws -> CivilDateRange {
        try CivilDateRange(first:date(.month(year:y,month:m)),last:date(.month(year:y2,month:m2)))
    }
    private func anchors(_ scene: TemporalScene) -> [CivilDate] {
        scene.elements.filter{$0.role == .dayNumber}.compactMap(\.anchor)
    }
    private func numbers(_ scene: TemporalScene) -> [String] {
        scene.elements.compactMap {
            guard $0.role == .dayNumber,case let .text(s,x,y,t) = $0.primitive else { return nil }
            return "\(s)|\(x)|\(y)|\(t.size)"
        }
    }

    func testCoverageAndPeriodIdentity() throws {
        let q = try projection(.quarter(date(.quarter(year:2024,quarter:1))))
        XCTAssertEqual(q.profile,.quarter)
        XCTAssertEqual(q.months.count,3)
        XCTAssertEqual(q.days.count,91)
        XCTAssertTrue(q.days.contains(try date(.day(year:2024,month:2,day:29))))
        let h = try projection(.halfYear(year:date(.year(2026)),half:.second))
        XCTAssertEqual(h.profile,.halfYear)
        XCTAssertEqual(h.days.count,184)
        XCTAssertEqual(h.days.first,try date(.day(year:2026,month:7,day:1)))
        XCTAssertEqual(h.days.last,try date(.day(year:2026,month:12,day:31)))
        let y = try projection(.year(date(.year(2024))))
        XCTAssertEqual(y.days.count,366)
        XCTAssertEqual(Set(y.days).count,366)
        let cross = try projection(.months(range(2026,11,2027,1)))
        XCTAssertEqual(cross.profile,.multiMonth)
        XCTAssertEqual(cross.days.count,92)
        XCTAssertEqual(cross.days.last,try date(.day(year:2027,month:1,day:31)))
        XCTAssertTrue(cross.monthLabels[2].contains("2027"))
    }

    func testFixedSixWeekSlotsAndStableGeometryAcrossAllProfiles() throws {
        let projections = [
            try projection(.months(range(2026,11,2027,1))),
            try projection(.quarter(date(.quarter(year:2026,quarter:4)))),
            try projection(.halfYear(year:date(.year(2026)),half:.second)),
            try projection(.year(date(.year(2024))))
        ]
        let renderer = MonthFacetRenderer(tokens:try DesignTokens.atlas(),measurer:FacetFixtureMetrics())
        for p in projections {
            let size = Size(width:900,height:p.months.count <= 3 ? 410 : p.months.count == 6 ? 680 : 1200)
            let base = try renderer.scene(projection:p,mode:.structure,theme:.editorial,size:size)
            XCTAssertEqual(anchors(base),p.days)
            XCTAssertEqual(base.elements.filter{$0.role == .emptyPadding}.count,42*p.months.count-p.days.count)
            XCTAssertEqual(base.elements.filter{$0.role == .facetTitle}.compactMap(\.anchor),p.months.map(\.month))
            XCTAssertEqual(base.elements.filter{$0.role == .weekdayLabel}.count,7*p.months.count)
            XCTAssertTrue(base.elements.filter{$0.role == .emptyPadding}.allSatisfy{$0.anchor == nil})
            let day = p.days[10]
            let seam = try XCTUnwrap(p.months[0].cells.compactMap { cell -> CivilDate? in if case let .day(d)=cell {return d};return nil }.last)
            let next = try bridge.day(after:seam)
            let r = try CivilDateRange(first:seam,last:next)
            for theme in ThemeName.allCases {
                let highlight = try renderer.scene(projection:p,mode:.highlight(days:[day],ranges:[r]),theme:theme,size:size)
                XCTAssertEqual(numbers(highlight),numbers(base))
                XCTAssertEqual(highlight.elements.filter{$0.role == .highlightRange}.count,2)
                XCTAssertEqual(highlight.elements.filter{$0.role == .highlightSingle}.compactMap(\.anchor),[day])
                let annotation = try renderer.scene(projection:p,mode:.annotation([day:[.accent,.warm,.secondary]]),theme:theme,size:size)
                XCTAssertEqual(numbers(annotation),numbers(base))
                XCTAssertEqual(annotation.elements.filter{$0.role == .annotationDot || $0.role == .annotationGlyph}.compactMap(\.accessibilityLabel),["accent","warm","secondary"])
                let svg = SVGExporter.render(annotation)
                XCTAssertEqual(svg,SVGExporter.render(annotation))
                XCTAssertTrue(svg.contains("data-month=\""))
            }
        }
    }

    func testBoundsAndAdmission() throws {
        XCTAssertThrowsError(try projection(.months(range(2026,1,2026,1))))
        XCTAssertThrowsError(try projection(.months(range(2026,1,2027,1))))
        XCTAssertThrowsError(try projection(.year(date(.month(year:2026,month:1)))))
        XCTAssertThrowsError(try projection(.quarter(date(.year(2026)))))
        XCTAssertThrowsError(try projection(.halfYear(year:date(.month(year:2026,month:1)),half:.first)))
        let p = try projection(.year(date(.year(2026))))
        let renderer = MonthFacetRenderer(tokens:try DesignTokens.atlas(),measurer:FacetFixtureMetrics())
        let size = Size(width:900,height:1200), day = p.days[0]
        let outside = try date(.day(year:2025,month:12,day:31))
        XCTAssertThrowsError(try renderer.scene(projection:p,mode:.highlight(days:[outside],ranges:[]),theme:.editorial,size:size))
        XCTAssertThrowsError(try renderer.scene(projection:p,mode:.highlight(days:[],ranges:[range(2026,1,2026,2)]),theme:.editorial,size:size))
        XCTAssertThrowsError(try renderer.scene(projection:p,mode:.annotation([day:[.accent,.warm,.secondary,.accent]]),theme:.editorial,size:size))
        XCTAssertThrowsError(try renderer.scene(projection:p,mode:.structure,theme:.editorial,size:Size(width:800,height:500)))
        XCTAssertThrowsError(try renderer.scene(projection:p,mode:.structure,theme:.editorial,size:Size(width:.nan,height:1200)))
        let clipped = try CivilDateRange(first:outside,last:day)
        let scene = try renderer.scene(projection:p,mode:.highlight(days:[],ranges:[clipped]),theme:.editorial,size:size)
        XCTAssertEqual(scene.elements.filter{$0.role == .highlightRange}.count,1)
    }

    func testEqualWeekColumnsAndSundayFirst() throws {
        let sunday = CalendarBridge(localeIdentifier:"de_DE",displayFirstWeekday:.sunday)
        let p = try MonthFacetProjection(period:.year(date(.year(2021))),bridge:sunday)
        XCTAssertEqual(p.months[1].cells[0],.padding)
        XCTAssertEqual(p.months[1].cells[1],.day(try date(.day(year:2021,month:2,day:1))))
        XCTAssertEqual(p.days.count,365)
        XCTAssertEqual(p.months[0].weekdayLabels,p.months[11].weekdayLabels)
    }
}
