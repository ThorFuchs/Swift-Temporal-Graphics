import XCTest
import TemporalCore
import TemporalFoundation

final class CalendarBridgeTests: XCTestCase {
    let bridge = CalendarBridge(localeIdentifier:"en_US",displayFirstWeekday:.monday)
    private func date(_ granule: DateGranule) throws -> CivilDate {
        try CivilDate(calendarSystem:.gregorianISO,granule:granule)
    }
    func testMonthAndISOWeek() throws {
        let feb = try date(.month(year:2024,month:2))
        XCTAssertEqual(try bridge.days(in:feb).count,29)
        let last = try date(.day(year:2020,month:12,day:31))
        XCTAssertEqual(try bridge.isoWeek(of:last),try date(.week(weekYear:2020,week:53)))
        let next = try bridge.day(after:last)
        XCTAssertEqual(next,try date(.day(year:2021,month:1,day:1)))
        XCTAssertEqual(try bridge.isoWeek(of:next),try date(.week(weekYear:2020,week:53)))
        XCTAssertEqual(try bridge.weekday(of:next),.friday)
        XCTAssertEqual(bridge.weekdayLabels().count,7)
        let sunday = CalendarBridge(localeIdentifier:"en_US",displayFirstWeekday:.sunday)
        XCTAssertEqual(try sunday.isoWeek(of:next),try bridge.isoWeek(of:next))
        XCTAssertNotEqual(sunday.weekdayLabels().first,bridge.weekdayLabels().first)
    }
    func testExplicitCoverage() throws {
        let month = try date(.month(year:2024,month:2))
        XCTAssertEqual(try bridge.coverage(of:month).dayCount,29)
        XCTAssertEqual(try bridge.coverage(of:date(.quarter(year:2024,quarter:1))).dayCount,91)
        XCTAssertEqual(try bridge.coverage(of:date(.year(2024))).dayCount,366)
        let week = try bridge.coverage(of:date(.week(weekYear:2020,week:53)))
        XCTAssertEqual(week.dayCount,7)
        XCTAssertEqual(week.first,try date(.day(year:2020,month:12,day:28)))
        XCTAssertEqual(week.last,try date(.day(year:2021,month:1,day:3)))
        XCTAssertEqual(try bridge.coverage(of:date(.century(firstYear:2001))).dayCount,36524)
    }
    func testHostDayBoundsAreNotNominalDurations() throws {
        let spring = try date(.day(year:2026,month:3,day:29))
        let autumn = try date(.day(year:2026,month:10,day:25))
        XCTAssertEqual(try bridge.hostDayBounds(spring,zoneIdentifier:"Europe/Berlin").duration,23*3600)
        XCTAssertEqual(try bridge.hostDayBounds(autumn,zoneIdentifier:"Europe/Berlin").duration,25*3600)
        let skipped = try date(.day(year:2011,month:12,day:30))
        XCTAssertThrowsError(try bridge.hostDayBounds(skipped,zoneIdentifier:"Pacific/Apia"))
        XCTAssertThrowsError(try bridge.hostDayBounds(spring,zoneIdentifier:"Not/AZone"))
        XCTAssertThrowsError(try bridge.hostDayBounds(date(.year(2026)),zoneIdentifier:"UTC"))
    }
}
