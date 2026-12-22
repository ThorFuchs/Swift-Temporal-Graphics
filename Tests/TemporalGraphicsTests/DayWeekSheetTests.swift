import XCTest
import TemporalCore
import TemporalFoundation
import TemporalDesign
import TemporalGraphics
import TemporalSVG

/// Fixture metrics as in the other sheet tests (cap 0.728 em).
private struct DayWeekFixtureMetrics: SheetTextMeasurer {
    func measure(_ text: String,style: TextStyle) -> TextMetrics {
        let em = text.reduce(0.0) { sum,c in
            sum + (c.isNumber ? 0.62 : c == " " ? 0.26 : c.isUppercase ? 0.70 : c == "." ? 0.27 : 0.55)
        }
        return TextMetrics(width:em*style.size,ascent:style.size*0.97,descent:style.size*0.24)
    }
    func capHeightPerEm(fontFamily: String) -> Double { 0.728 }
}

/// Step 5 of the TG10 plan (TG11, draft E2): day card, folio, week strip and grid.
final class DayWeekSheetTests: XCTestCase {
    private let measurer = DayWeekFixtureMetrics()
    private let bridge = CalendarBridge(localeIdentifier:"de_DE",displayFirstWeekday:.monday)
    private func day(_ y: Int,_ m: Int,_ d: Int) -> CivilDate {
        try! CivilDate(calendarSystem:.gregorianISO,granule:.day(year:y,month:m,day:d))
    }
    private func write(_ name: String,_ layout: DayWeekSheetLayout) throws {
        guard let dir = ProcessInfo.processInfo.environment["TG10B_PREVIEW"] else { return }
        let url = URL(fileURLWithPath:dir)
        try FileManager.default.createDirectory(at:url,withIntermediateDirectories:true)
        let scene = try DayWeekSheetRenderer(tokens:try DesignTokens.atlas(),measurer:measurer).scene(layout,theme:.editorial)
        try SVGExporter.render(scene).write(to:url.appendingPathComponent(name+".svg"),atomically:true,encoding:.utf8)
        print("PREVIEW \(name) \(layout.geometry.arrangement.rawValue) u=\(layout.geometry.u) stage=\(layout.report.stage) reserved=\(layout.report.reserved.map(\.rawValue))")
    }

    func testWeekSemanticsFollowTheThursdayRule() throws {
        let week = try SheetDayWeek(weekContaining:day(2026,12,30),bridge:bridge)
        XCTAssertEqual(week.days.count,7)
        XCTAssertEqual(week.days[0].number,28)
        XCTAssertEqual(week.weekNumber,53)
        // The week of 28 December to 3 January shows December: its Thursday is the 31st.
        XCTAssertEqual(week.artworkMonth.monthNumber,12)
        XCTAssertEqual(week.titles.count,3)
        XCTAssertTrue(week.titles[0].contains("Dezember"))
        XCTAssertTrue(week.titles[0].contains("Januar"))
        // A Sunday-first display week is no ISO week: no week number.
        let us = try SheetDayWeek(weekContaining:day(2026,12,16),
                                  bridge:CalendarBridge(localeIdentifier:"en_US",displayFirstWeekday:.sunday))
        XCTAssertEqual(us.days[0].weekday,.sunday)
        XCTAssertNil(us.weekNumber)
        let iso = try SheetDayWeek(isoWeek:CivilDate(calendarSystem:.gregorianISO,granule:.week(weekYear:2026,week:51)),
                                   bridge:CalendarBridge(localeIdentifier:"en_US",displayFirstWeekday:.sunday))
        XCTAssertEqual(iso.days[0].weekday,.monday)
        XCTAssertEqual(iso.weekNumber,51)
    }

    func testDayCardKeepsTheLargeNumberAndGivesWayInStages() throws {
        let sheet = try SheetDayWeek(day:day(2026,12,24),bridge:bridge)
        let content = DayWeekSheetContent(holidays:[day(2026,12,24):["Heiligabend"]])
        let card = try DayWeekSheetLayout(sheet:sheet,preset:.dayCard,medium:.screen,size:Size(width:360,height:360),
                                          content:content,measurer:measurer)
        XCTAssertEqual(card.report.stage,0)
        let number = card.geometry.texts.first { $0.role == .dayNumber }!
        XCTAssertEqual(number.value,"24")
        XCTAssertEqual(number.tone,.warm)
        XCTAssertEqual(number.fontSize*0.728,5*card.geometry.u,accuracy:1e-6)
        XCTAssertEqual(number.label,"Donnerstag, 24. Dezember 2026: Heiligabend")
        // A small widget: the number gives way (3d) before everything shrinks.
        let small = try DayWeekSheetLayout(sheet:sheet,preset:.dayCard,medium:.screen,size:Size(width:110,height:110),
                                           content:content,measurer:measurer)
        XCTAssertGreaterThanOrEqual(small.report.stage,3)
        XCTAssertTrue(small.report.reserved.contains(.dayNumber))
        try write("card-360",card)
        try write("card-110",small)
        let band = try DayWeekSheetLayout(sheet:sheet,preset:DayWeekSheetPreset.dayCard.decorated(SheetDecoration(band:.init(ratio:3,ratios:[3,4]))),
                                          medium:.screen,size:Size(width:320,height:480),content:content,measurer:measurer)
        XCTAssertNotNil(band.geometry.image)
        try write("card-band-320x480",band)
    }

    func testWeekGridChoosesByMediumAndFillsTheSheet() throws {
        let week = try SheetDayWeek(weekContaining:day(2026,12,16),bridge:bridge)
        let entries: [CivilDate: [SheetEntry]] = [day(2026,12,14):[SheetEntry("Zahnarzt",time:"9:30")],
                                                 day(2026,12,17):[SheetEntry("Elternabend",time:"19:00"),SheetEntry("Geschenke")],
                                                 day(2026,12,19):[SheetEntry("Weihnachtsmarkt")]]
        let content = DayWeekSheetContent(entries:entries)
        let screen = try DayWeekSheetLayout(sheet:week,preset:.weekGrid,medium:.screen,size:Size(width:1200,height:560),
                                            content:content,measurer:measurer)
        XCTAssertEqual(screen.geometry.arrangement,.sevenColumns)
        XCTAssertEqual(screen.geometry.fields.count,7)
        let a5 = try DayWeekSheetLayout(sheet:week,preset:.weekGrid,medium:.print(viewingDistance:0.5),
                                        size:Size(width:595.28,height:419.53),content:content,measurer:measurer)
        XCTAssertEqual(a5.geometry.arrangement,.fourThree)
        XCTAssertEqual(a5.geometry.fields.count,8)
        XCTAssertNil(a5.geometry.fields.last?.day)
        XCTAssertFalse(a5.geometry.noteLines.isEmpty)
        XCTAssertEqual(a5.geometry.texts.filter { $0.role == .contentBody && $0.value == "Zahnarzt" }.count,1)
        try write("grid-1200x560",screen)
        try write("grid-a5-print",a5)
    }

    func testStripAndFolioArrangements() throws {
        let week = try SheetDayWeek(weekContaining:day(2026,12,23),bridge:bridge)
        let holidays: [CivilDate: [String]] = [day(2026,12,24):["Heiligabend"],day(2026,12,25):["1. Weihnachtstag"],
                                               day(2026,12,26):["2. Weihnachtstag"]]
        let wide = try DayWeekSheetLayout(sheet:week,preset:.weekStrip,medium:.screen,size:Size(width:720,height:220),
                                          content:DayWeekSheetContent(holidays:holidays),measurer:measurer)
        XCTAssertEqual(wide.geometry.arrangement,.horizontal)
        let tall = try DayWeekSheetLayout(sheet:week,preset:.weekStrip,medium:.screen,size:Size(width:300,height:640),
                                          content:DayWeekSheetContent(holidays:holidays,entries:[day(2026,12,21):[SheetEntry("Büro bis 13 Uhr")]]),
                                          measurer:measurer)
        XCTAssertEqual(tall.geometry.arrangement,.vertical)
        try write("strip-720x220",wide)
        try write("strip-300x640",tall)
        let sheet = try SheetDayWeek(day:day(2026,12,21),bridge:bridge)
        let notes = DayWeekSheetContent(entries:[day(2026,12,21):[SheetEntry("Team-Runde",time:"9:00"),SheetEntry("Mittag mit Anna",time:"12:30"),
                                                                  SheetEntry("Paket abholen")]])
        let beside = try DayWeekSheetLayout(sheet:sheet,preset:.dayFolio,medium:.screen,size:Size(width:720,height:340),
                                            content:notes,measurer:measurer)
        XCTAssertEqual(beside.geometry.arrangement,.beside)
        let stacked = try DayWeekSheetLayout(sheet:sheet,preset:.dayFolio,medium:.screen,size:Size(width:300,height:520),
                                             content:notes,measurer:measurer)
        XCTAssertEqual(stacked.geometry.arrangement,.stacked)
        try write("folio-720x340",beside)
        try write("folio-300x520",stacked)
    }

    func testGridChainEndsInTheVerticalStrip() throws {
        let week = try SheetDayWeek(weekContaining:day(2026,12,16),bridge:bridge)
        let size = Size(width:200,height:600)
        XCTAssertThrowsError(try DayWeekSheetLayout(sheet:week,preset:.weekGrid,medium:.screen,size:size,measurer:measurer)) { error in
            guard case let SheetLayoutError.doesNotFit(report) = error else { return XCTFail("\(error)") }
            XCTAssertEqual(report.suggestion,"week-strip")
        }
        let (layout,bottleneck) = try DayWeekSheetLayout.resolve(sheet:week,preset:.weekGrid,medium:.screen,size:size,measurer:measurer)
        XCTAssertEqual(layout.geometry.arrangement,.vertical)
        XCTAssertEqual(bottleneck?.status,.bottleneck)
        try write("chain-200x600",layout)
    }

    func testFlexibleHeightFollowsTheContent() throws {
        let week = try SheetDayWeek(weekContaining:day(2026,12,16),bridge:bridge)
        let phone = try DayWeekSheetLayout(sheet:week,preset:.weekStrip,medium:.screen,width:.fixed(375),height:.content,
                                           measurer:measurer)
        XCTAssertEqual(phone.geometry.size.width,375)
        XCTAssertLessThan(phone.geometry.size.height,2000)
        XCTAssertLessThanOrEqual(phone.report.stage,3)
        try write("strip-flex-375",phone)
    }
}
