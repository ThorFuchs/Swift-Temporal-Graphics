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
