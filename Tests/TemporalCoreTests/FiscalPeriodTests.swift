import XCTest
import TemporalCore

final class FiscalPeriodTests: XCTestCase {
    private func day(_ y: Int,_ m: Int,_ d: Int = 1) throws -> CivilDate {
        try CivilDate(calendarSystem:.gregorianISO,granule:.day(year:y,month:m,day:d))
    }

    func testNamingNotIdentityAndJanuaryConvention() throws {
        let calendar = try FiscalCalendar(startMonth:4)
        let a = try FiscalYear(calendar:calendar,labelYear:2026,naming:.startYear)
        let b = try FiscalYear(calendar:calendar,labelYear:2027,naming:.endYear)
        XCTAssertEqual(a,b); XCTAssertEqual(a.startYear,2026); XCTAssertEqual(a.endYear,2027)
        XCTAssertEqual(a.labelYear(.startYear),2026); XCTAssertEqual(a.labelYear(.endYear),2027)
        let jan = try FiscalCalendar(startMonth:1)
        let y = try FiscalYear(calendar:jan,startYear:2026)
        XCTAssertEqual(y.labelYear(.endYear),2026)
        XCTAssertNotEqual(a,y)
    }

    func testAllTwelveStartsAndQuarterHalfYearPartitions() throws {
        for start in 1...12 {
            let calendar = try FiscalCalendar(startMonth:start)
            for y in [1600,1900,1999,2000,2023,2024,2026,9998] {
                let fy = try FiscalYear(calendar:calendar,startYear:y)
                let months = try FiscalPeriod.year(fy).months()
                XCTAssertEqual(months.count,12); XCTAssertEqual(Set(months).count,12)
                var quarters: [CivilDate] = [], halves: [CivilDate] = []
                for q in 1...4 {
                    let v = try FiscalQuarter(year:fy,quarter:q)
                    quarters += try FiscalPeriod.quarter(v).months()
                }
                for h in 1...2 {
                    halves += try FiscalPeriod.halfYear(FiscalHalfYear(year:fy,half:h)).months()
                }
                XCTAssertEqual(quarters,months); XCTAssertEqual(halves,months)
                for (offset,month) in months.enumerated() {
                    guard case let .month(cy,cm) = month.granule else { return XCTFail("month expected") }
                    XCTAssertEqual(cy,y+(start+offset-1)/12)
                    XCTAssertEqual(cm,(start+offset-1)%12+1)
                    let date = try day(cy,cm)
                    XCTAssertEqual(try calendar.year(containing:date),fy)
                    XCTAssertEqual(try calendar.period(containing:date).quarter,offset/3+1)
                }
            }
        }
    }

    func testExactBoundariesAndAdmission() throws {
        let calendar = try FiscalCalendar(startMonth:10)
        XCTAssertEqual(try calendar.period(containing:day(2026,9,30)).quarter,4)
        XCTAssertEqual(try calendar.period(containing:day(2026,10,1)).quarter,1)
        XCTAssertEqual(try calendar.period(containing:day(2027,1,1)).quarter,2)
        XCTAssertThrowsError(try FiscalCalendar(startMonth:0))
        XCTAssertThrowsError(try FiscalCalendar(startMonth:13))
        XCTAssertThrowsError(try FiscalYear(calendar:calendar,startYear:9999))
        XCTAssertThrowsError(try FiscalYear(calendar:calendar,startYear:Int.max))
        XCTAssertThrowsError(try FiscalYear(calendar:calendar,labelYear:1600,naming:.endYear))
        XCTAssertThrowsError(try FiscalYear(calendar:calendar,labelYear:Int.min,naming:.endYear))
        XCTAssertThrowsError(try calendar.year(containing:day(1600,1)))
        XCTAssertThrowsError(try calendar.year(containing:CivilDate(calendarSystem:.gregorianISO,granule:.year(2026))))
        let y = try FiscalYear(calendar:calendar,startYear:2026)
        XCTAssertThrowsError(try FiscalQuarter(year:y,quarter:5))
        XCTAssertThrowsError(try FiscalHalfYear(year:y,half:0))
        XCTAssertEqual(try FiscalPeriod.year(FiscalYear(calendar:FiscalCalendar(startMonth:1),startYear:9999)).months().count,12)
    }
}
