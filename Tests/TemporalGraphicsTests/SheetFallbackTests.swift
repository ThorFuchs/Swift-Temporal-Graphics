import XCTest
import TemporalCore
import TemporalFoundation
import TemporalDesign
import TemporalGraphics
import TemporalSVG

/// Fixture metrics as in the other sheet tests (cap 0.728 em).
private struct ListFixtureMetrics: SheetTextMeasurer {
    func measure(_ text: String,style: TextStyle) -> TextMetrics {
        let em = text.reduce(0.0) { sum,c in
            sum + (c.isNumber ? 0.62 : c == " " ? 0.26 : c.isUppercase ? 0.70 : c == "." ? 0.27 : 0.55)
        }
        return TextMetrics(width:em*style.size,ascent:style.size*0.97,descent:style.size*0.24)
    }
    func capHeightPerEm(fontFamily: String) -> Double { 0.728 }
}

/// Step 4 of the TG10 plan: month list, fallback chain, vertical alignment, flexible mode.
final class SheetFallbackTests: XCTestCase {
    private let measurer = ListFixtureMetrics()
    private func month(_ y: Int,_ m: Int,locale: String = "de_DE") throws -> SheetMonth {
        try SheetMonth(month:CivilDate(calendarSystem:.gregorianISO,granule:.month(year:y,month:m)),
                       bridge:CalendarBridge(localeIdentifier:locale,displayFirstWeekday:.monday))
    }

    func testListPicksColumnsByLargestU() throws {
        let dec = try month(2026,12)
        // A narrow strip: one column, the strip calendar.
        let strip = try MonthListLayout(month:dec,medium:.screen,size:Size(width:120,height:900),measurer:measurer)
        XCTAssertEqual(strip.geometry.columns,1)
        XCTAssertEqual(strip.geometry.entries.count,31)
        XCTAssertEqual(strip.report.status,.ok)
        // The bottleneck of draft E1 (164 × 172 pt): several columns at a legible u.
        let small = try MonthListLayout(month:dec,medium:.screen,size:Size(width:164,height:172),measurer:measurer)
        XCTAssertGreaterThan(small.geometry.columns,1)
        XCTAssertGreaterThanOrEqual(small.geometry.u,8)
        // Week breaks: a hairline before each Monday that does not open a column.
        let mondays = small.geometry.entries.filter { $0.startsWeek }
        XCTAssertEqual(small.geometry.weekRules.count,mondays.count)
        XCTAssertTrue(mondays.allSatisfy { $0.weekday == 0 })
        // Every line stays inside the sheet.
        let last = small.geometry.entries.map(\.baseline).max()!
        XCTAssertLessThanOrEqual(last,172)
        for k in 0..<small.geometry.columns {
            XCTAssertLessThanOrEqual(small.geometry.columnX[k]+small.geometry.columnWidth,164+1e-6)
        }
        XCTAssertThrowsError(try MonthListLayout(month:dec,medium:.screen,size:Size(width:40,height:40),measurer:measurer)) {
            guard case let SheetLayoutError.doesNotFit(report) = $0 else { return XCTFail("\($0)") }
            XCTAssertEqual(report.status,.bottleneck)
            XCTAssertNil(report.suggestion)
        }
    }

    func testFallbackChainEndsInTheListAndSaysSo() throws {
        let dec = try month(2026,12)
        // The sheet refuses with a suggestion; resolve() follows it only when asked.
        XCTAssertThrowsError(try MonthSheetLayout(month:dec,preset:.compact,medium:.screen,size:Size(width:164,height:172),
                                                  measurer:measurer)) {
            guard case let SheetLayoutError.doesNotFit(report) = $0 else { return XCTFail("\($0)") }
            XCTAssertEqual(report.suggestion,"month-list")
        }
        let outcome = try MonthSheetLayout.resolve(month:dec,preset:.generous,medium:.screen,
                                                   size:Size(width:164,height:172),measurer:measurer)
        guard case let .list(list,bottleneck) = outcome else { return XCTFail("expected the list") }
        XCTAssertEqual(bottleneck.suggestion,"month-compact")
        XCTAssertEqual(bottleneck.status,.bottleneck)
        XCTAssertGreaterThan(list.geometry.columns,1)
        // Room enough: the sheet itself.
        guard case .sheet = try MonthSheetLayout.resolve(month:dec,preset:.compact,medium:.screen,
                                                         size:Size(width:360,height:360),measurer:measurer)
        else { return XCTFail("expected the sheet") }
    }

    func testListSceneCarriesNamesWeekdaysAndMarks() throws {
        let may = try month(2027,5)
        var preset = MonthListPreset.standard
        preset.markReserve = true
        let layout = try MonthListLayout(month:may,preset:preset,medium:.screen,size:Size(width:220,height:900),measurer:measurer)
        let day = { (d: Int) in try! CivilDate(calendarSystem:.gregorianISO,granule:.day(year:2027,month:5,day:d)) }
        let marks = SheetMarks(holidays:[day(1):["Tag der Arbeit"],day(6):["Christi Himmelfahrt"]],
                               marks:[day(12):[.accent],day(20):[.accent,.warm]])
        let scene = try MonthListRenderer(tokens:try DesignTokens.atlas(),measurer:measurer)
            .scene(layout,theme:.editorial,marks:marks)
        XCTAssertEqual(scene.elements.filter { $0.role == .dayNumber }.count,31)
        XCTAssertEqual(scene.elements.filter { $0.role == .weekdayLabel }.count,31)
        XCTAssertEqual(scene.elements.filter { $0.role == .annotationDot || $0.role == .annotationGlyph }.count,3)
        let six = scene.elements.first { $0.role == .dayNumber && $0.anchor == day(6) }
        XCTAssertEqual(six?.accessibilityLabel,"6. Mai, Donnerstag: Christi Himmelfahrt")
        // Without the reserve, marks are refused.
        let plain = try MonthListLayout(month:may,medium:.screen,size:Size(width:220,height:900),measurer:measurer)
        XCTAssertThrowsError(try MonthListRenderer(tokens:try DesignTokens.atlas(),measurer:measurer)
            .scene(plain,theme:.editorial,marks:marks))
        if let dir = ProcessInfo.processInfo.environment["TG10B_PREVIEW"] {
            let url = URL(fileURLWithPath:dir)
            try FileManager.default.createDirectory(at:url,withIntermediateDirectories:true)
            try SVGExporter.render(scene).write(to:url.appendingPathComponent("list-strip.svg"),atomically:true,encoding:.utf8)
            let small = try MonthListLayout(month:try month(2026,12),medium:.screen,size:Size(width:164,height:172),measurer:measurer)
            try SVGExporter.render(try MonthListRenderer(tokens:try DesignTokens.atlas(),measurer:measurer)
                .scene(small,theme:.editorial)).write(to:url.appendingPathComponent("list-small.svg"),atomically:true,encoding:.utf8)
            print("PREVIEW list-small columns=\(small.geometry.columns) u=\(small.geometry.u) stage=\(small.report.stage)")
        }
    }

    func testVerticalAlignmentMovesTheRestAbove() throws {
        let dec = try month(2026,12)
        var preset = SheetPreset.compact
        let top = try MonthSheetLayout(month:dec,preset:preset,medium:.screen,size:Size(width:360,height:700),measurer:measurer)
        let rest = top.geometry.margins.bottom-top.geometry.margins.top
        XCTAssertGreaterThan(rest,50)
        preset.verticalAlignment = .optical
        let optical = try MonthSheetLayout(month:dec,preset:preset,medium:.screen,size:Size(width:360,height:700),measurer:measurer)
        XCTAssertEqual(optical.geometry.gridY-top.geometry.gridY,0.4*rest,accuracy:1e-6)
        XCTAssertEqual(optical.geometry.margins.bottom-optical.geometry.margins.top,0.2*rest,accuracy:1e-6)
        preset.verticalAlignment = .center
        let centre = try MonthSheetLayout(month:dec,preset:preset,medium:.screen,size:Size(width:360,height:700),measurer:measurer)
        XCTAssertEqual(centre.geometry.margins.bottom,centre.geometry.margins.top,accuracy:1e-6)
        XCTAssertEqual(centre.geometry.u,top.geometry.u)
    }

    func testFlexibleModeFollowsDraftRules() throws {
        let dec = try month(2026,12)
        let ideal = try SheetLegibility.of(.screen,role:.month).uIdeal
        // Width only: the height follows from u(W) at the ideal cell height.
        let byWidth = try MonthSheetLayout(month:dec,preset:.compact,medium:.screen,width:.fixed(375),height:.content,
                                           measurer:measurer)
        XCTAssertEqual(byWidth.geometry.size.width,375)
        XCTAssertLessThan(byWidth.geometry.size.height,375)
        XCTAssertEqual(byWidth.report.stage,0)
        XCTAssertGreaterThanOrEqual(byWidth.geometry.u,ideal)
        let open = try MonthSheetLayout(month:dec,preset:.compact,medium:.screen,size:Size(width:375,height:5000),measurer:measurer)
        XCTAssertEqual(byWidth.geometry.u,open.geometry.u,accuracy:open.geometry.u*1e-3)
        // A smaller height would cost u or a stage.
        let tighter = try MonthSheetLayout(month:dec,preset:.compact,medium:.screen,
                                           size:Size(width:375,height:byWidth.geometry.size.height-2),measurer:measurer)
        XCTAssertTrue(tighter.report.stage > 0 || tighter.geometry.u < byWidth.geometry.u*(1-1e-4))
        // Height only: the width follows.
        let byHeight = try MonthSheetLayout(month:dec,preset:.compact,medium:.screen,width:.content,height:.fixed(320),
                                            measurer:measurer)
        XCTAssertEqual(byHeight.geometry.size.height,320)
        XCTAssertLessThan(byHeight.geometry.size.width,20_000)
        // Ranges with a shortfall: the binding axis grows until u_ideal holds at stage 0.
        let band = SheetPreset.compact.decorated(SheetDecoration(band:SheetDecoration.Band(ratio:4)))
        let exact = try MonthSheetLayout(month:dec,preset:band,medium:.screen,size:Size(width:300,height:300),measurer:measurer)
        XCTAssertGreaterThan(exact.report.stage,0)
        let grown = try MonthSheetLayout(month:dec,preset:band,medium:.screen,
                                         width:.range(minimum:280,ideal:300,maximum:480),
                                         height:.range(minimum:260,ideal:300,maximum:600),measurer:measurer)
        XCTAssertEqual(grown.report.stage,0)
        XCTAssertGreaterThanOrEqual(grown.geometry.u,ideal-1e-6)
        XCTAssertGreaterThan(grown.geometry.size.height,300)
        // Ranges with a surplus: the format shrinks onto the content, not below the minimum.
        let shrunk = try MonthSheetLayout(month:dec,preset:.compact,medium:.screen,
                                          width:.range(minimum:300,ideal:600,maximum:600),
                                          height:.range(minimum:300,ideal:600,maximum:600),measurer:measurer)
        XCTAssertLessThan(shrunk.geometry.size.width,600)
        XCTAssertLessThan(shrunk.geometry.size.height,600)
        XCTAssertGreaterThanOrEqual(shrunk.geometry.size.width,300)
        XCTAssertEqual(shrunk.report.status,.surplus)
        XCTAssertThrowsError(try MonthSheetLayout(month:dec,preset:.compact,medium:.screen,width:.content,height:.content,
                                                  measurer:measurer))
    }
}
