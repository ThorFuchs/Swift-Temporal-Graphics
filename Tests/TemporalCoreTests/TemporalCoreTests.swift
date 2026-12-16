import XCTest
import TemporalCore

final class TemporalCoreTests: XCTestCase {
    private func date(_ granule: DateGranule) throws -> CivilDate {
        try CivilDate(calendarSystem:.gregorianISO,granule:granule)
    }
    func testCalendarGranules() throws {
        XCTAssertNoThrow(try date(.day(year:2024,month:2,day:29)))
        XCTAssertThrowsError(try date(.day(year:2025,month:2,day:29)))
        XCTAssertThrowsError(try date(.day(year:1900,month:2,day:29)))
        XCTAssertNoThrow(try date(.day(year:2000,month:2,day:29)))
        XCTAssertThrowsError(try date(.day(year:2026,month:0,day:1)))
        XCTAssertThrowsError(try date(.day(year:Int.min,month:1,day:1)))
        XCTAssertNoThrow(try date(.week(weekYear:2020,week:53)))
        XCTAssertThrowsError(try date(.week(weekYear:2021,week:53)))
        XCTAssertThrowsError(try date(.quarter(year:2026,quarter:5)))
        XCTAssertNoThrow(try date(.decade(firstYear:2020)))
        XCTAssertNoThrow(try date(.century(firstYear:2001)))
        XCTAssertNoThrow(try date(.millennium(firstYear:2001)))
        XCTAssertThrowsError(try date(.century(firstYear:2000)))
        let year = try date(.year(2026)), month = try date(.month(year:2026,month:1))
        XCTAssertNotEqual(year,month)
        XCTAssertThrowsError(try year.precedes(month))
    }
    func testDateRange() throws {
        let jan = try date(.month(year:2026,month:1)), feb = try date(.month(year:2026,month:2))
        let range = try CivilDateRange(first:jan,last:feb)
        XCTAssertTrue(try range.contains(jan))
        XCTAssertTrue(try range.contains(feb))
        XCTAssertFalse(try range.contains(date(.month(year:2026,month:3))))
        XCTAssertThrowsError(try range.contains(date(.year(2026))))
        XCTAssertThrowsError(try CivilDateRange(first:feb,last:jan))
    }
    func testTimePrecisionAndBounds() throws {
        let hours = try CivilTime(hour:0)
        let minutes = try CivilTime(hour:0,minute:0)
        XCTAssertNotEqual(hours,minutes)
        XCTAssertNil(hours.minute)
        XCTAssertEqual(hours.nominalNanosecondCoverage,0..<3_600_000_000_000)
        XCTAssertEqual(minutes.nominalNanosecondCoverage,0..<60_000_000_000)
        XCTAssertEqual(try CivilTime(hour:0,minute:0,second:0).nominalNanosecondCoverage,0..<1_000_000_000)
        XCTAssertEqual(try CivilTime(hour:0,minute:0,second:0,millisecond:1).nominalNanosecondCoverage,1_000_000..<2_000_000)
        XCTAssertEqual(try CivilTime(hour:0,minute:0,second:0,microsecond:1).nominalNanosecondCoverage,1_000..<2_000)
        XCTAssertEqual(try CivilTime(hour:23,minute:59,second:59,nanosecond:999_999_999).nominalNanosecondCoverage,
                       86_399_999_999_999..<86_400_000_000_000)
        XCTAssertThrowsError(try CivilTime(hour:24))
        XCTAssertThrowsError(try CivilTime(hour:0,minute:0,second:60))
        XCTAssertThrowsError(try CivilTime(hour:0,minute:0,second:0,millisecond:1000))
    }
    func testExactMetricArithmetic() throws {
        let huge = try ExactInteger(decimal:"999999999999999999999999999999999999999")
        let one = ExactInteger(1)
        XCTAssertEqual((huge+one).description,"1000000000000000000000000000000000000000")
        XCTAssertEqual((huge-huge).description,"0")
        XCTAssertEqual((one-huge).description,"-999999999999999999999999999999999999998")
        XCTAssertEqual(try ExactInteger(decimal:"-000"),ExactInteger(0))
        XCTAssertEqual(ExactInteger(Int64.min).description,String(Int64.min))
        XCTAssertLessThan(-huge,-one)
        XCTAssertThrowsError(try ExactInteger(decimal:"1.0"))
        let instant = TemporalInstant(nanoseconds:huge)
        let delta = TemporalDuration(nanoseconds:one)
        XCTAssertEqual((instant+delta)-instant,delta)
        XCTAssertEqual((instant+delta)-delta,instant)
        for a in -30...30 {
            for b in -30...30 {
                XCTAssertEqual(ExactInteger(Int64(a))+ExactInteger(Int64(b)),ExactInteger(Int64(a+b)))
                XCTAssertEqual(ExactInteger(Int64(a))-ExactInteger(Int64(b)),ExactInteger(Int64(a-b)))
            }
        }
    }
}
