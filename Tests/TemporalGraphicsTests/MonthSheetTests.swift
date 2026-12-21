import XCTest
import TemporalCore
import TemporalFoundation
import TemporalDesign
import TemporalGraphics

/// Deterministic metrics fixture, proportioned like a grotesque (cap 0.728 em,
/// tabular figures 0.62 em). Not a real font; real fonts are measured on Apple.
private struct SheetFixtureMetrics: SheetTextMeasurer {
    func measure(_ text: String,style: TextStyle) -> TextMetrics {
        let em = text.reduce(0.0) { sum,c in
            sum + (c.isNumber ? 0.62 : c == " " ? 0.26 : c.isUppercase ? 0.70 : c == "." ? 0.27 : 0.55)
        }
        return TextMetrics(width:em*style.size,ascent:style.size*0.97,descent:style.size*0.24)
    }
    func capHeightPerEm(fontFamily: String) -> Double { 0.728 }
}

final class MonthSheetTests: XCTestCase {
    private let measurer = SheetFixtureMetrics()
    private func month(_ y: Int,_ m: Int,locale: String = "de_DE",first: Weekday = .monday) throws -> SheetMonth {
        try SheetMonth(month:CivilDate(calendarSystem:.gregorianISO,granule:.month(year:y,month:m)),
                       bridge:CalendarBridge(localeIdentifier:locale,displayFirstWeekday:first))
    }
    private func solve(_ month: SheetMonth,_ w: Double,_ h: Double,preset: SheetPreset = .compact,
                       medium: SheetMedium = .screen,fitting: SheetFitting = .compensate(maxStage:4)) throws -> MonthSheetLayout {
        try MonthSheetLayout(month:month,preset:preset,medium:medium,size:Size(width:w,height:h),fitting:fitting,
                             theme:DesignTokens.atlas().theme(.modernist),measurer:measurer)
    }
    private func weeks(_ m: SheetMonth) -> [Int] { (0..<m.rows).map(m.weekNumber(row:)) }

    func testCalendarSemanticsAndThursdayRule() throws {
        let dec = try month(2026,12)
        XCTAssertEqual(dec.rows,5)
        XCTAssertEqual(weeks(dec),[49,50,51,52,53])
        XCTAssertEqual(try month(2021,2).rows,4)
        XCTAssertEqual(try month(2020,8).rows,6)
        let jan = try month(2021,1)
        XCTAssertEqual(jan.weekNumbers[0].granule,.week(weekYear:2020,week:53))
        XCTAssertEqual(jan.weekAccessibleName(row:0),"Kalenderwoche 53 des Jahres 2020")
        // Sunday start: the row carries the ISO week of its Thursday.
        let sunday = try month(2021,1,locale:"en_US",first:.sunday)
        XCTAssertEqual(sunday.weekdays.first,.sunday)
        XCTAssertEqual(weeks(sunday),[53,1,2,3,4,5])
        XCTAssertEqual(sunday.weekNumberHeading,"Wk")
        XCTAssertEqual(dec.weekdayNames.first,"Montag")
        XCTAssertEqual(dec.monthName,"Dezember")
    }

    func testPrintLegibilityFollowsVisualAngle() throws {
        let wall = try SheetLegibility.of(.print(viewingDistance:1.5),role:.month)
        XCTAssertEqual(wall.uIdeal,24.5,accuracy:0.05)
        XCTAssertEqual(wall.uMin,14.8,accuracy:0.05)
        XCTAssertEqual(wall.uMax,1.6*wall.uIdeal,accuracy:1e-9)
        XCTAssertThrowsError(try SheetLegibility.of(.print(viewingDistance:.nan),role:.month))
    }

    func testCompactSheetReachesIdealWithoutCompensation() throws {
        let layout = try solve(month(2026,12),360,360)
        let g = layout.geometry
        XCTAssertEqual(layout.report.status,.ok)
        XCTAssertEqual(layout.report.stage,0)
        XCTAssertGreaterThanOrEqual(g.u,12.4)
        XCTAssertLessThanOrEqual(g.u,16)
        XCTAssertTrue(SheetPreset.compact.cellRatio.contains(g.cellRatio))
        let last = g.cell(row:4,column:6)
        XCTAssertLessThanOrEqual(last.x+last.width,360+1e-6)
        XCTAssertLessThanOrEqual(last.y+last.height,360+1e-6)
        XCTAssertEqual(g.margins.left,g.margins.right,accuracy:1e-6)
        XCTAssertGreaterThanOrEqual(g.gapX,0.12*g.u)
        // Week column precedes the grid by at least 2 · g_x.
        let column = try XCTUnwrap(g.weekColumn)
        XCTAssertGreaterThanOrEqual(g.gridX-(column.x+column.width),2*g.gapX-1e-6)
    }

    func testRefusePolicyKeepsTheExistingContract() throws {
        let m = try month(2026,12)
        XCTAssertThrowsError(try solve(m,300,300,fitting:.refuse)) { error in
            guard case let .doesNotFit(report) = error as? SheetLayoutError else { return XCTFail("\(error)") }
            XCTAssertEqual(report.status,.bottleneck)
            XCTAssertEqual(report.stage,1)
            XCTAssertNil(report.suggestion)
            XCTAssertFalse(report.deficit.isEmpty)
        }
        let compensated = try solve(m,300,300)
        XCTAssertEqual(compensated.report.status,.ok)
        XCTAssertGreaterThan(compensated.report.stage,0)
        XCTAssertEqual(compensated.geometry.u,12.4,accuracy:1e-9)
    }

    func testCompensationStagesAreOrderedAndReported() throws {
        let m = try month(2026,12)
        var previous = 0
        for width in stride(from:360.0,through:200,by:-20) {
            let layout = try solve(m,width,width)
            XCTAssertGreaterThanOrEqual(layout.report.stage,previous,"\(width)")
            previous = layout.report.stage
            XCTAssertEqual(layout.report.trace.first?.stage,"0")
            if layout.report.stage == 0 {
                XCTAssertEqual(layout.geometry.u,min(layout.report.uStar,16.0),accuracy:1e-6)
            } else if layout.report.stage < 4 {
                XCTAssertEqual(layout.geometry.u,12.4,accuracy:1e-9)
            }
        }
        XCTAssertGreaterThanOrEqual(previous,3)
    }

    func testBottleneckSuggestsTheFallbackPreset() throws {
        XCTAssertThrowsError(try solve(month(2026,12),164,172)) { error in
            guard case let .doesNotFit(report) = error as? SheetLayoutError else { return XCTFail("\(error)") }
            XCTAssertEqual(report.stage,5)
            XCTAssertEqual(report.suggestion,"month-list")
            XCTAssertEqual(report.binding,.width)
            XCTAssertGreaterThan(report.deficit[.width] ?? 0,0)
        }
    }

    func testUStarGrowsWithTheSheet() throws {
        let m = try month(2026,12)
        var last = 0.0
        for width in stride(from:240.0,through:520,by:40) {
            let layout = try solve(m,width,width)
            let free = try XCTUnwrap(layout.report.trace.first).uStar
            XCTAssertGreaterThanOrEqual(free,last-1e-6)
            last = free
        }
        let surplus = try solve(m,900,900)
        XCTAssertEqual(surplus.report.status,.surplus)
        XCTAssertEqual(surplus.geometry.u,16,accuracy:1e-9)
    }

    func testRowModesKeepTheGridTopAcrossASeries() throws {
        var natural6 = SheetPreset.compact; natural6.rows = .natural6
        let feb = try solve(month(2021,2),300,320,preset:natural6)
        let aug = try solve(month(2020,8),300,320,preset:natural6)
        XCTAssertEqual(feb.geometry.referenceRows,6)
        XCTAssertEqual(feb.geometry.drawnRows,4)
        XCTAssertEqual(feb.geometry.gridY,aug.geometry.gridY,accuracy:1e-6)
        XCTAssertEqual(feb.geometry.cellHeight,aug.geometry.cellHeight,accuracy:1e-6)
        XCTAssertGreaterThan(feb.geometry.freeBelowGrid,aug.geometry.freeBelowGrid)
        let fill = try solve(month(2021,2),300,320)
        XCTAssertEqual(fill.geometry.referenceRows,4)
        XCTAssertGreaterThan(fill.geometry.cellHeight,feb.geometry.cellHeight)
        var fixed = SheetPreset.compact; fixed.rows = .fixed6
        XCTAssertEqual(try solve(month(2021,2),300,320,preset:fixed).geometry.drawnRows,6)
    }

    func testWallPrintGivesWayWithWeekdayFormsFirst() throws {
        // A3 portrait, 297 × 420 mm, viewing distance 1.5 m.
        let layout = try solve(month(2026,12),841.89,1190.55,preset:.wallPrint,medium:.print(viewingDistance:1.5))
        XCTAssertEqual(layout.report.status,.ok)
        XCTAssertEqual(layout.geometry.u,24.5,accuracy:0.05)
        XCTAssertEqual(layout.report.weekdayForm,.short)
        XCTAssertEqual(layout.report.reserved,[.weekdays])
        XCTAssertGreaterThanOrEqual(layout.geometry.margins.left,28.35)
    }

    func testLongTitleIsAbbreviatedNotWrapped() throws {
        var big = SheetPreset.compact; big.titleCap = SheetToken(3.0,2.4); big.showsWeekNumbers = false
        let layout = try solve(month(2026,9),240,300,preset:big)
        XCTAssertTrue(layout.report.titleAbbreviated)
        XCTAssertTrue(layout.report.reserved.contains(.title))
        XCTAssertLessThanOrEqual(layout.geometry.title.width,layout.geometry.cellWidth*7+layout.geometry.gapX*6+1e-6)
    }

    func testSceneCarriesIdentityAndAccessibleNames() throws {
        let renderer = MonthSheetRenderer(tokens:try DesignTokens.atlas(),measurer:measurer)
        let m = try month(2021,1)
        let layout = try renderer.layout(month:m,preset:.compact,medium:.screen,size:Size(width:360,height:400),
                                         fitting:.compensate(maxStage:4),theme:.modernist)
        let day = try CivilDate(calendarSystem:.gregorianISO,granule:.day(year:2021,month:1,day:12))
        let scene = try renderer.scene(layout,mode:.highlight(days:[day],ranges:[]),theme:.modernist)
        let numbers = scene.elements.filter { $0.role == .dayNumber }
        XCTAssertEqual(numbers.count,31)
        XCTAssertEqual(Set(numbers.compactMap(\.anchor)).count,31)
        let sizes = Set(numbers.compactMap { e -> Double? in
            if case let .text(_,_,_,style) = e.primitive { return style.size }; return nil })
        XCTAssertEqual(sizes.count,1)
        let weekdays = scene.elements.filter { $0.role == .weekdayLabel }
        XCTAssertEqual(weekdays.map(\.accessibilityLabel),m.weekdayNames)
        let weeks = scene.elements.filter { $0.role == .weekIdentity && $0.anchor != nil }
        XCTAssertEqual(weeks.first?.accessibilityLabel,"Kalenderwoche 53 des Jahres 2020")
        XCTAssertEqual(scene.elements.filter { $0.role == .highlightSingle }.map(\.anchor),[day])
        // Week number shares the baseline of its row's day numbers.
        guard case let .text(_,_,weekBaseline,_) = weeks[1].primitive,
              case let .text(_,_,dayBaseline,_) = numbers[3].primitive else { return XCTFail() }
        XCTAssertEqual(weekBaseline,dayBaseline,accuracy:1e-9)
        XCTAssertThrowsError(try renderer.scene(layout,mode:.content([:]),theme:.modernist))
    }
}
