import XCTest
import Foundation
import TemporalCore
import TemporalFoundation
import TemporalDesign
import TemporalGraphics
import TemporalSVG

/// Same deterministic fixture as the month-sheet tests (not a real font).
private struct YearFixtureMetrics: SheetTextMeasurer {
    func measure(_ text: String,style: TextStyle) -> TextMetrics {
        let em = text.reduce(0.0) { sum,c in
            sum + (c.isNumber ? 0.62 : c == " " ? 0.26 : c.isUppercase ? 0.70 : c == "." ? 0.27 : 0.55)
        }
        return TextMetrics(width:em*style.size,ascent:style.size*0.97,descent:style.size*0.24)
    }
    func capHeightPerEm(fontFamily: String) -> Double { 0.728 }
}

final class YearSheetTests: XCTestCase {
    private let measurer = YearFixtureMetrics()
    private typealias D = SheetDecoration
    private func months(_ year: Int = 2027,locale: String = "de_DE") throws -> [SheetMonth] {
        try YearSheetRenderer.months(year:year,bridge:CalendarBridge(localeIdentifier:locale,displayFirstWeekday:.monday))
    }
    private func solve(_ preset: YearSheetPreset,_ w: Double,_ h: Double,medium: SheetMedium = .screen,
                       mode: YearSheetMode = .sheet,fitting: SheetFitting = .standard) throws -> YearSheetLayout {
        try YearSheetLayout(months:months(),preset:preset,medium:medium,size:Size(width:w,height:h),mode:mode,
                            fitting:fitting,measurer:measurer)
    }

    func testTilesShareUnitAndDimensions() throws {
        let year = try solve(.screen,600,800)
        let g = year.geometry
        XCTAssertEqual(g.tiles.count,12)
        XCTAssertEqual(g.columns*g.rows,12)
        let first = g.tiles[0]
        for tile in g.tiles {
            XCTAssertEqual(tile.layout.geometry.u,g.u,accuracy:1e-12)
            XCTAssertEqual(tile.rect.width,first.rect.width,accuracy:1e-9)
            XCTAssertEqual(tile.rect.height,first.rect.height,accuracy:1e-9)
            XCTAssertEqual(tile.layout.geometry.title.fontSize,first.layout.geometry.title.fontSize,accuracy:1e-12)
            XCTAssertEqual(tile.layout.geometry.drawnRows,6)
            XCTAssertEqual(tile.layout.geometry.cellWidth,first.layout.geometry.cellWidth,accuracy:1e-9)
            // Tiles stay inside the sheet and do not overlap their neighbours.
            XCTAssertGreaterThanOrEqual(tile.rect.x,0)
            XCTAssertLessThanOrEqual(tile.rect.x+tile.rect.width,600+1e-9)
            XCTAssertLessThanOrEqual(tile.rect.y+tile.rect.height,800+1e-9)
        }
        // Reading order is row by row.
        XCTAssertEqual(g.tiles[1].rect.y,g.tiles[0].rect.y)
        XCTAssertGreaterThan(g.tiles[g.columns].rect.y,g.tiles[0].rect.y)
        XCTAssertEqual(g.tiles.map { $0.layout.month.monthNumber },Array(1...12))
        XCTAssertEqual(g.title?.text,"2027")
        XCTAssertEqual(Set(g.tiles.map { $0.layout.report.titleAbbreviated }).count,1)
    }

    func testColumnChoiceFollowsSheetShape() throws {
        // Portrait sheet: 3 × 4; landscape: 4 × 3 or 6 × 2; narrow tall: 2 × 6.
        XCTAssertEqual(try solve(.screen,600,800).geometry.columns,3)
        XCTAssertGreaterThanOrEqual(try solve(.screen,1200,700).geometry.columns,4)
        XCTAssertEqual(try solve(.screen,420,1300).geometry.columns,2)
        let candidates = try solve(.screen,600,800).report.candidates
        XCTAssertEqual(candidates.map(\.columns),[1,2,3,4,6])
        let chosen = candidates.first { $0.columns == 3 }!.uStar
        XCTAssertTrue(candidates.allSatisfy { $0.uStar <= chosen*1.02 })
    }

    func testScrollModeTakesMostColumnsReachingIdealAndGrows() throws {
        let year = try solve(.screen,375,0,mode:.scroll)
        XCTAssertEqual(year.report.mode,.scroll)
        XCTAssertEqual(year.geometry.u,8,accuracy:1e-9)
        XCTAssertEqual(year.geometry.columns,2)
        let last = year.geometry.tiles[11].rect
        XCTAssertGreaterThan(year.geometry.size.height,last.y+last.height)
        // A wider screen admits more columns at the same u.
        XCTAssertGreaterThan(try solve(.screen,1024,0,mode:.scroll).geometry.columns,2)
    }

    func testOneColumnAlternatesSideImages() throws {
        let preset = YearSheetPreset.screen.decorated(D(side:D.Side(ratio:2.0/3)))
        var single = preset; single.columns = [1]
        let year = try solve(single,390,0,mode:.scroll)
        let sides = year.geometry.tiles.map { $0.layout.geometry.side! }
        XCTAssertLessThan(sides[0].rect.x,sides[1].rect.x)
        XCTAssertEqual(sides[0].rect.x,sides[2].rect.x,accuracy:1e-9)
    }

    func testPrintYearWithBandsReportsAndRefuses() throws {
        let preset = YearSheetPreset.print.decorated(D(band:D.Band(ratio:4)))
        let a3 = try solve(preset,841.89,1190.55,medium:.print(viewingDistance:0.75))
        XCTAssertEqual(a3.geometry.columns,3)
        XCTAssertNotNil(a3.geometry.tiles[0].layout.geometry.band)
        XCTAssertGreaterThanOrEqual(a3.geometry.tiles[0].rect.x,28.35-1e-9)
        // A postcard cannot hold a print year view: refusal with a report.
        XCTAssertThrowsError(try solve(preset,300,420,medium:.print(viewingDistance:0.75))) { error in
            guard case let SheetLayoutError.doesNotFit(report) = error else { return XCTFail("\(error)") }
            XCTAssertEqual(report.status,.bottleneck)
            XCTAssertTrue(report.trace.contains { $0.stage.hasPrefix("columns:") })
        }
        XCTAssertThrowsError(try YearSheetLayout(months:Array(months().prefix(6)),preset:.screen,medium:.screen,
                                                 size:Size(width:600,height:800),measurer:measurer))
    }

    func testSceneDrawsTitleAndTwelveTiles() throws {
        let renderer = YearSheetRenderer(tokens:try DesignTokens.atlas(),measurer:measurer)
        let preset = YearSheetPreset.screen.decorated(D(band:D.Band(ratio:4)))
        let layout = try renderer.layout(months:months(),preset:preset,medium:.screen,size:Size(width:900,height:1200))
        let scene = try renderer.scene(layout,theme:.editorial)
        XCTAssertEqual(scene.elements.filter { $0.role == .periodTitle }.count,1)
        XCTAssertEqual(scene.elements.filter { $0.role == .facetTitle }.count,12)
        XCTAssertEqual(scene.elements.filter { $0.role == .dayNumber }.count,365)
        XCTAssertEqual(scene.elements.filter { $0.role == .surface }.count,1)
        XCTAssertGreaterThanOrEqual(scene.elements.filter { $0.role == .imagePlaceholder }.count,12)
        if let dir = ProcessInfo.processInfo.environment["TG10B_PREVIEW"] {
            try writePreviews(renderer,to:URL(fileURLWithPath:dir))
        }
    }

    /// Local study only (fixture metrics, fallback font in rsvg).
    private func writePreviews(_ r: YearSheetRenderer,to dir: URL) throws {
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        func out(_ name: String,_ preset: YearSheetPreset,_ w: Double,_ h: Double,medium: SheetMedium = .screen,
                 mode: YearSheetMode = .sheet,theme: ThemeName = .editorial) throws {
            let layout = try r.layout(months:months(),preset:preset,medium:medium,size:Size(width:w,height:h),mode:mode)
            try SVGExporter.render(try r.scene(layout,theme:theme)).write(to:dir.appendingPathComponent(name+".svg"),
                                                                       atomically:true,encoding:.utf8)
            print("CANDIDATES \(name) \(layout.report.candidates.map { "\($0.columns):\(Int($0.uStar*100))/\(Int($0.uStarCompensated*100))" })")
            print("BAND \(name) \(layout.geometry.tiles[0].layout.geometry.band?.ratio ?? 0) reserved=\(layout.report.tile.reserved)")
            print("PREVIEW \(name) columns=\(layout.geometry.columns) u=\(layout.geometry.u) status=\(layout.report.tile.status) stage=\(layout.report.tile.stage) h=\(layout.geometry.size.height)")
        }
        try out("year-a3-band4",YearSheetPreset.print.decorated(D(band:D.Band(ratio:4))),841.89,1190.55,medium:.print(viewingDistance:0.75))
        try out("year-a3-landscape-band",YearSheetPreset.print.decorated(D(band:D.Band(ratio:3))),1190.55,841.89,medium:.print(viewingDistance:0.75))
        try out("year-plain-600x800",.screen,600,800)
        try out("year-tablet-side",YearSheetPreset.screen.decorated(D(side:D.Side(ratio:1))),1024,1366)
        try out("year-scroll-375",.screen,375,0,mode:.scroll)
        var single = YearSheetPreset.screen.decorated(D(side:D.Side(ratio:2.0/3))); single.columns = [1]
        try out("year-scroll-390-side",single,390,0,mode:.scroll)
        try out("year-midnight-band",YearSheetPreset.screen.decorated(D(band:D.Band(ratio:3))),1200,700,theme:.midnight)
    }
}

final class SheetMarksTests: XCTestCase {
    private let measurer = YearFixtureMetrics()
    private func day(_ y: Int,_ m: Int,_ d: Int) -> CivilDate {
        try! CivilDate(calendarSystem:.gregorianISO,granule:.day(year:y,month:m,day:d))
    }
    private func may() throws -> SheetMonth {
        try SheetMonth(month:CivilDate(calendarSystem:.gregorianISO,granule:.month(year:2027,month:5)),
                       bridge:CalendarBridge(localeIdentifier:"de_DE",displayFirstWeekday:.monday))
    }
    private var holidays: SheetMarks {
        SheetMarks(holidays:[day(2027,5,1):["Tag der Arbeit"],day(2027,5,6):["Christi Himmelfahrt"],
                             day(2027,5,17):["Pfingstmontag"]],
                   marks:[day(2027,5,12):[.accent],day(2027,5,20):[.accent,.warm,.secondary]])
    }

    func testReserveAndLegendShapeTheLayout() throws {
        let month = try may(), marks = holidays
        let plain = try MonthSheetLayout(month:month,preset:.compact,medium:.screen,size:Size(width:420,height:520),measurer:measurer)
        let preset = SheetPreset.compact.reserving(marks:true,legend:marks.legendEntries(in:month).map(\.text))
        XCTAssertEqual(marks.legendEntries(in:month).map(\.text),["1 Tag der Arbeit","6 Christi Himmelfahrt","17 Pfingstmontag"])
        let marked = try MonthSheetLayout(month:month,preset:preset,medium:.screen,size:Size(width:420,height:520),measurer:measurer)
        let g = marked.geometry
        XCTAssertEqual(g.markReserve,0.75*g.u,accuracy:1e-9)
        XCTAssertGreaterThanOrEqual(g.cellHeight,g.u+2*g.padding+g.markReserve-1e-9)
        let legend = try XCTUnwrap(g.legend)
        XCTAssertEqual(legend.lines,2)
        let gridBottom = g.gridY+Double(g.referenceRows)*g.cellHeight+Double(g.referenceRows-1)*g.gapY
        XCTAssertGreaterThan(legend.top,gridBottom)
        XCTAssertLessThanOrEqual(legend.top+2*legend.lineHeight,520+1e-9)
        XCTAssertLessThanOrEqual(g.u,plain.geometry.u+1e-9)
    }

    func testHolidaysAndMarksInTheScene() throws {
        let renderer = MonthSheetRenderer(tokens:try DesignTokens.atlas(),measurer:measurer)
        let month = try may(), marks = holidays
        let preset = SheetPreset.compact.reserving(marks:true,legend:marks.legendEntries(in:month).map(\.text))
        let layout = try renderer.layout(month:month,preset:preset,medium:.screen,size:Size(width:420,height:540))
        let scene = try renderer.scene(layout,theme:.editorial,marks:marks)
        let theme = try DesignTokens.atlas().theme(.editorial)
        let first = scene.elements.first { $0.role == .dayNumber && $0.anchor == day(2027,5,1) }!
        guard case let .text(_,_,_,style) = first.primitive else { return XCTFail() }
        XCTAssertEqual(style.color,theme.warm)
        XCTAssertEqual(first.accessibilityLabel,"1. Mai: Tag der Arbeit")
        XCTAssertEqual(scene.elements.filter { $0.role == .annotationDot }.count,2)
        XCTAssertEqual(scene.elements.filter { $0.role == .annotationGlyph }.count,2)
        let legend = scene.elements.filter { $0.role == .contentBody }
        XCTAssertEqual(legend.count,3)
        // Marks without a reserve, or outside the month, are refused.
        let bare = try renderer.layout(month:month,preset:.compact,medium:.screen,size:Size(width:420,height:540))
        XCTAssertThrowsError(try renderer.scene(bare,theme:.editorial,marks:SheetMarks(marks:[day(2027,5,3):[.accent]])))
        XCTAssertThrowsError(try renderer.scene(layout,theme:.editorial,marks:SheetMarks(marks:[day(2027,6,3):[.accent]])))
        if let dir = ProcessInfo.processInfo.environment["TG10B_PREVIEW"] {
            try FileManager.default.createDirectory(atPath:dir,withIntermediateDirectories:true)
            try SVGExporter.render(scene).write(toFile:dir+"/marks-may.svg",atomically:true,encoding:.utf8)
            let year = YearSheetRenderer(tokens:try DesignTokens.atlas(),measurer:measurer)
            let months = try YearSheetRenderer.months(year:2027,bridge:CalendarBridge(localeIdentifier:"de_DE",displayFirstWeekday:.monday))
            var yp = YearSheetPreset.print.decorated(SheetDecoration(band:.init(ratio:4))); yp.tile = yp.tile.reserving(marks:true)
            let yl = try year.layout(months:months,preset:yp,medium:.print(viewingDistance:0.75),size:Size(width:841.89,height:1190.55))
            try SVGExporter.render(try year.scene(yl,theme:.editorial,marks:marks)).write(toFile:dir+"/marks-year.svg",atomically:true,encoding:.utf8)
        }
    }
}
