import XCTest
import TemporalCore
import TemporalFoundation
import TemporalGraphics
import TemporalDesign
import TemporalSVG

private struct FiscalMetrics: TextMeasurer {
    func measure(_ text: String,style: TextStyle) -> TextMetrics {
        TextMetrics(width:Double(text.count)*style.size*0.52,ascent:style.size*0.78,descent:style.size*0.22)
    }
}

final class FiscalGraphicsTests: XCTestCase {
    func testProfileIdentityAndStableGeometry() throws {
        let year = try FiscalYear(calendar:FiscalCalendar(startMonth:4),startYear:2026)
        let bridge = try GregorianPresentation(locale:.enGB).bridge
        let config: [(FiscalPeriod,MonthFacetProfile,Int,String)] = [
            (.year(year),.fiscalYear,1200,"FY 2027"),
            (.quarter(try FiscalQuarter(year:year,quarter:4)),.fiscalQuarter,410,"FY 2027 / Q4"),
            (.halfYear(try FiscalHalfYear(year:year,half:2)),.fiscalHalfYear,680,"FY 2027 / H2")]
        let renderer = MonthFacetRenderer(tokens:try DesignTokens.atlas(),measurer:FiscalMetrics())
        for (period,profile,height,title) in config {
            let p = try MonthFacetProjection(period:.fiscal(period,naming:.endYear),bridge:bridge)
            let other = try MonthFacetProjection(period:.fiscal(period,naming:.startYear),bridge:bridge)
            XCTAssertEqual(p.profile,profile); XCTAssertEqual(p.title,title)
            XCTAssertEqual(p.days,other.days); XCTAssertNotEqual(p.title,other.title)
            XCTAssertEqual(p.days.count,try bridge.coverage(of:period).dayCount)
            XCTAssertTrue(p.monthLabels.allSatisfy{$0.contains("2026") || $0.contains("2027")})
            let size = Size(width:900,height:Double(height))
            let base = try renderer.scene(projection:p,mode:.structure,theme:.editorial,size:size)
            let mode = try renderer.scene(projection:p,mode:.annotation([p.days[10]:[.accent,.warm,.secondary]]),theme:.editorial,size:size)
            func dayGeometry(_ scene: TemporalScene) -> [String] {
                scene.elements.compactMap {
                    guard $0.role == .dayNumber,case let .text(t,x,y,s) = $0.primitive else { return nil }
                    return "\(t)|\(x)|\(y)|\(s.size)"
                }
            }
            XCTAssertEqual(dayGeometry(base),dayGeometry(mode))
            XCTAssertEqual(base.fiscalIdentity,FiscalSceneIdentity(period:period,naming:.endYear))
            let svg = SVGExporter.render(base)
            XCTAssertTrue(svg.contains("data-fiscal-start-month=\"4\""))
            XCTAssertTrue(svg.contains("data-fiscal-start-year=\"2026\""))
            XCTAssertTrue(svg.contains("data-fiscal-label-year=\"2027\""))
            XCTAssertTrue(svg.contains("data-fiscal-period=\"\(period.kind.rawValue)\""))
            XCTAssertTrue(svg.contains("data-fiscal-period-index=\"\(period.index)\""))
            XCTAssertEqual(base.elements.filter{$0.role == .dayNumber}.compactMap(\.anchor),p.days)
        }
    }
    func testGregorianOutputDoesNotAcquireFiscalMetadata() throws {
        let bridge = CalendarBridge(localeIdentifier:"en_US",displayFirstWeekday:.monday)
        let p = try MonthFacetProjection(period:.year(CivilDate(calendarSystem:.gregorianISO,granule:.year(2026))),bridge:bridge)
        let renderer = MonthFacetRenderer(tokens:try DesignTokens.atlas(),measurer:FiscalMetrics())
        let scene = try renderer.scene(projection:p,mode:.structure,theme:.editorial,size:Size(width:900,height:1200))
        XCTAssertNil(p.fiscalIdentity); XCTAssertNil(scene.fiscalIdentity)
        XCTAssertFalse(SVGExporter.render(scene).contains("data-fiscal-"))
        XCTAssertEqual(p.title,"2026")
    }
}
