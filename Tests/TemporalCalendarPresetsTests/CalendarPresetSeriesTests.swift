import XCTest
import TemporalCore
import TemporalFoundation
import TemporalDesign
import TemporalGraphics
@testable import TemporalCalendarPresets

final class CalendarPresetSeriesTests: XCTestCase {
    private func day(_ y:Int,_ m:Int,_ d:Int) throws -> CivilDate {
        try CivilDate(calendarSystem:.gregorianISO,granule:.day(year:y,month:m,day:d))
    }
    private func range(_ y:Int) throws -> CivilDateRange {
        try CivilDateRange(first:day(y,1,1),last:day(y,12,31))
    }
    func testCensusAndPilotConservation() throws {
        let series = try CalendarPresetSeries.bundled()
        XCTAssertEqual(series.years,2024...2028)
        XCTAssertEqual(series.presetIDs.count,7)
        var count=0
        for y in series.years {
            for id in series.presetIDs {
                count += try series.events(presetID:id,in:range(y),admission:.includeRuleProjections).count
            }
        }
        XCTAssertEqual(count,351)
        let old=try CalendarPresetCatalog.bundled()
        for p in old.presets {
            XCTAssertEqual(try series.preset(p.id,year:2027).events,p.events)
        }
    }
    func testExceptionalHolidayAndExplicitBasis() throws {
        let s=try CalendarPresetSeries.bundled()
        let rows=try s.events(presetID:"gb-scotland",in:range(2026))
        let special=try XCTUnwrap(rows.first { $0.event.id == "world-cup-2026" })
        XCTAssertEqual(special.event.day,try day(2026,6,15))
        XCTAssertEqual(special.basis,.publishedSchedule)
        XCTAssertFalse(try s.events(presetID:"gb-scotland",in:range(2027)).contains { $0.event.id == "world-cup-2026" })
        XCTAssertThrowsError(try s.events(presetID:"de-national",in:range(2028))) {
            XCTAssertEqual($0 as? CalendarPresetError,.ruleProjectionNotAdmitted)
        }
        XCTAssertEqual(try s.events(presetID:"fr-national",in:range(2028),admission:.includeRuleProjections).count,11)
        XCTAssertThrowsError(try s.events(presetID:"DE",in:range(2028)))
    }
    func testCrossYearObservedDateAndNoPartialCoverage() throws {
        let s=try CalendarPresetSeries.bundled()
        let r=try CivilDateRange(first:day(2027,12,24),last:day(2028,1,3))
        let results=try s.events(presetID:"us-federal-regular",in:r)
        XCTAssertEqual(results.map(\.event.day),[try day(2027,12,24),try day(2027,12,31)])
        XCTAssertEqual(results.last?.event.nominalDay,try day(2028,1,1))
        XCTAssertEqual(results.last?.event.occurrence,.substitute)
        let gb=try s.annotations(presetID:"gb-england-wales",in:r)
        XCTAssertEqual(Set(gb.keys),Set([try day(2027,12,27),try day(2027,12,28),try day(2028,1,3)]))
        let missing=try CivilDateRange(first:day(2028,12,31),last:day(2029,1,1))
        XCTAssertThrowsError(try s.events(presetID:"gb-england-wales",in:missing)) {
            XCTAssertEqual($0 as? CalendarPresetError,.outsideCoverage)
        }
    }
    func testDistinctScopeAndSameDayEvents() throws {
        let s=try CalendarPresetSeries.bundled()
        let federal=try s.preset("us-federal-regular",year:2025)
        XCTAssertEqual(federal.coverage,.federalRegularSchedule)
        XCTAssertEqual(federal.kind,.federalHoliday)
        XCTAssertFalse(federal.events.contains { $0.id == "inauguration" })
        let d=try day(2024,5,9)
        let a=try s.annotations(presetID:"fr-national",in:CivilDateRange(first:d,last:d),admission:.includeRuleProjections)
        XCTAssertEqual(a[d]?.first?.event.id,"ascension")
    }
}
