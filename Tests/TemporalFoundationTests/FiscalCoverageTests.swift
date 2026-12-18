import XCTest
import TemporalCore
import TemporalFoundation

final class FiscalCoverageTests: XCTestCase {
    private func day(_ y: Int,_ m: Int,_ d: Int) throws -> CivilDate {
        try CivilDate(calendarSystem:.gregorianISO,granule:.day(year:y,month:m,day:d))
    }
    func testLeapDayAndCrossYearCoverage() throws {
        let bridge = CalendarBridge(localeIdentifier:"de_DE",displayFirstWeekday:.monday)
        let year = try FiscalYear(calendar:FiscalCalendar(startMonth:4),startYear:2023)
        let full = try bridge.coverage(of:FiscalPeriod.year(year))
        XCTAssertEqual(full.first,try day(2023,4,1)); XCTAssertEqual(full.last,try day(2024,3,31))
        XCTAssertEqual(full.dayCount,366)
        let q = try bridge.coverage(of:FiscalPeriod.quarter(FiscalQuarter(year:year,quarter:4)))
        XCTAssertEqual(q.first,try day(2024,1,1)); XCTAssertEqual(q.last,try day(2024,3,31))
        XCTAssertEqual(q.dayCount,91)
        let h = try bridge.coverage(of:FiscalPeriod.halfYear(FiscalHalfYear(year:year,half:2)))
        XCTAssertEqual(h.first,try day(2023,10,1)); XCTAssertEqual(h.last,try day(2024,3,31))
        XCTAssertEqual(h.dayCount,183)
        for locale in GregorianPresentationLocale.allCases {
            let c = try GregorianPresentation(locale:locale).bridge.coverage(of:FiscalPeriod.year(year))
            XCTAssertEqual(c,full)
        }
    }
    func testAllStartsConserveCivilDays() throws {
        let bridge = CalendarBridge(localeIdentifier:"en_US",displayFirstWeekday:.sunday)
        for start in 1...12 {
            for y in [1900,2000,2023,2024,2026] {
                let year = try FiscalYear(calendar:FiscalCalendar(startMonth:start),startYear:y)
                let full = try bridge.coverage(of:FiscalPeriod.year(year))
                var parts: [CivilDayCoverage] = []
                for q in 1...4 {
                    parts.append(try bridge.coverage(of:FiscalPeriod.quarter(FiscalQuarter(year:year,quarter:q))))
                }
                XCTAssertEqual(parts.first?.first,full.first); XCTAssertEqual(parts.last?.last,full.last)
                XCTAssertEqual(parts.reduce(0){$0+$1.dayCount},full.dayCount)
                for i in 1..<parts.count {
                    XCTAssertEqual(try bridge.day(after:parts[i-1].last),parts[i].first)
                }
                XCTAssertTrue([365,366].contains(full.dayCount))
            }
        }
    }
}
