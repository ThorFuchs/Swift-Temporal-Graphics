import XCTest
import TemporalCore
import TemporalFoundation
import TemporalDesign
import TemporalGraphics
import TemporalSVG

private struct DayWeekMetrics: TextMeasurer {
    func measure(_ text: String,style: TextStyle) -> TextMetrics {
        TextMetrics(width:Double(text.count)*style.size*0.52,ascent:style.size*0.78,descent:style.size*0.22)
    }
}
final class DayWeekTests: XCTestCase {
    private func date(_ g: DateGranule) throws -> CivilDate {
        try CivilDate(calendarSystem:.gregorianISO,granule:g)
    }
    private func day(_ y: Int,_ m: Int,_ d: Int) throws -> CivilDate {
        try date(.day(year:y,month:m,day:d))
    }
    private func projection(_ context: DayWeekContext,locale: GregorianPresentationLocale = .enUS,
                            start: Weekday? = nil) throws -> DayWeekProjection {
        try DayWeekProjection(context:context,presentation:GregorianPresentation(locale:locale,firstWeekday:start),
                              mutedWeekdays:[.saturday,.sunday])
    }
    private func geometry(_ scene: TemporalScene) -> [String] {
        scene.elements.compactMap {
            guard [.dayNumber,.weekdayLabel,.dateMonthLabel].contains($0.role),
                  case let .text(s,x,y,t) = $0.primitive else { return nil }
            return "\($0.role.rawValue)|\(s)|\(x)|\(y)|\(t.size)"
        }
    }
    func testISOAndDisplayWeekDoNotConflate() throws {
        let iso=try date(.week(weekYear:2020,week:53))
        let p=try projection(.isoWeek(iso))
        XCTAssertEqual(p.firstWeekday,.monday)
        XCTAssertEqual(p.isoWeek,iso);XCTAssertEqual(p.isoWeekLabel,"2020-W53")
        XCTAssertEqual(p.days.map(\.date),[
            try day(2020,12,28),try day(2020,12,29),try day(2020,12,30),try day(2020,12,31),
            try day(2021,1,1),try day(2021,1,2),try day(2021,1,3)])
        let display=try projection(.displayWeek(containing:day(2021,1,1)))
        XCTAssertEqual(display.firstWeekday,.sunday)
        XCTAssertNil(display.isoWeek);XCTAssertNil(display.isoWeekLabel)
        XCTAssertEqual(display.days.first?.date,try day(2020,12,27))
        XCTAssertEqual(display.days.last?.date,try day(2021,1,2))
        let de=try projection(.displayWeek(containing:day(2021,1,1)),locale:.deDE)
        XCTAssertEqual(de.firstWeekday,.monday);XCTAssertEqual(de.days.map(\.date),p.days.map(\.date))
        XCTAssertNil(de.isoWeek)
    }
    func testModesStableAcrossAllProfiles() throws {
        let dayP=try projection(.day(day(2026,12,16)))
        let weekP=try projection(.isoWeek(date(.week(weekYear:2026,week:51))))
        let configs: [(DayWeekProfile,DayWeekProjection,Size,WeekStripOrientation)] = [
            (.dayCard,dayP,Size(width:480,height:440),.horizontal),
            (.dayFolio,dayP,Size(width:960,height:420),.horizontal),
            (.weekStrip,weekP,Size(width:1100,height:420),.horizontal),
            (.weekStrip,weekP,Size(width:650,height:1350),.vertical),
            (.weekGrid,weekP,Size(width:1240,height:470),.horizontal)
        ]
        let renderer=DayWeekRenderer(tokens:try DesignTokens.atlas(),measurer:DayWeekMetrics())
        for (profile,p,size,orientation) in configs {
            let date=p.days[p.days.count/2].date
            let range=try CivilDateRange(first:p.days[0].date,last:p.days[min(2,p.days.count-1)].date)
            for theme in ThemeName.allCases {
                let base=try renderer.scene(projection:p,profile:profile,mode:.structure,theme:theme,size:size,orientation:orientation)
                XCTAssertEqual(base.elements.filter{$0.role == .dayNumber}.compactMap(\.anchor),p.days.map(\.date))
                let highlight=try renderer.scene(projection:p,profile:profile,mode:.highlight(days:[date],ranges:[range]),theme:theme,size:size,orientation:orientation)
                XCTAssertEqual(geometry(highlight),geometry(base))
                XCTAssertEqual(highlight.elements.filter{$0.role == .highlightRange}.count,1)
                let annotation=try renderer.scene(projection:p,profile:profile,mode:.annotation([date:[.accent,.warm,.secondary]]),theme:theme,size:size,orientation:orientation)
                XCTAssertEqual(geometry(annotation),geometry(base))
                XCTAssertEqual(annotation.elements.filter{$0.role == .annotationDot || $0.role == .annotationGlyph}.compactMap(\.accessibilityLabel),["accent","warm","secondary"])
                if profile == .dayFolio || profile == .weekGrid {
                    let content=try renderer.scene(projection:p,profile:profile,mode:.content([date:["Note","Detail"]]),theme:theme,size:size,orientation:orientation)
                    XCTAssertEqual(geometry(content),geometry(base))
                    XCTAssertEqual(content.elements.filter{$0.role == .contentBody}.count,2)
                }
                let s=SVGExporter.render(annotation)
                XCTAssertEqual(s,SVGExporter.render(annotation))
                XCTAssertTrue(s.contains("data-date="))
                XCTAssertEqual(s.contains("data-iso-week="),p.days.count==7)
            }
        }
    }
    func testRejectsUnadmittedRequests() throws {
        let p=try projection(.day(day(2026,12,16))),d=p.days[0].date
        let r=DayWeekRenderer(tokens:try DesignTokens.atlas(),measurer:DayWeekMetrics())
        let size=Size(width:480,height:440)
        XCTAssertThrowsError(try r.scene(projection:p,profile:.weekGrid,mode:.structure,theme:.editorial,size:size))
        XCTAssertThrowsError(try r.scene(projection:p,profile:.dayCard,mode:.content([d:["N"]]),theme:.editorial,size:size))
        XCTAssertThrowsError(try r.scene(projection:p,profile:.dayCard,mode:.annotation([d:[.accent,.warm,.secondary,.accent]]),theme:.editorial,size:size))
        XCTAssertThrowsError(try r.scene(projection:p,profile:.dayCard,mode:.highlight(days:[day(2026,12,17)],ranges:[]),theme:.editorial,size:size))
        XCTAssertThrowsError(try r.scene(projection:p,profile:.dayCard,mode:.structure,theme:.editorial,size:Size(width:200,height:200)))
        XCTAssertThrowsError(try r.scene(projection:p,profile:.dayCard,mode:.structure,theme:.editorial,size:size,orientation:.vertical))
        XCTAssertThrowsError(try r.scene(projection:p,profile:.dayFolio,mode:.content([d:["L1","L2","L3","L4"]]),theme:.editorial,size:Size(width:960,height:420)))
        XCTAssertThrowsError(try projection(.isoWeek(d)))
        XCTAssertThrowsError(try projection(.day(date(.month(year:2026,month:12)))))
    }
}
