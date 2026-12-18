import XCTest
import TemporalCore
@testable import TemporalCalendarPresets

final class CalendarPresetR2Tests: XCTestCase {
    private func day(_ y: Int, _ m: Int, _ d: Int) throws -> CivilDate {
        try CivilDate(calendarSystem: .gregorianISO, granule: .day(year: y, month: m, day: d))
    }

    private func range(_ y: Int) throws -> CivilDateRange {
        try CivilDateRange(first: day(y, 1, 1), last: day(y, 12, 31))
    }

    func testEditionSelectionAndConservation() throws {
        let r1 = try CalendarPresetSeries.bundled()
        let r2 = try CalendarPresetSeries.bundled(edition: .r2)
        XCTAssertEqual(r1.revision, try CalendarPresetSeries.bundled(edition: .r1).revision)
        XCTAssertEqual(r2.revision, "observance-r2-2024-2028-v1")
        XCTAssertEqual(r2.presetIDs.count, 15)
        XCTAssertEqual(r2.years, r1.years)
        var count = 0
        for year in r2.years {
            for id in r2.presetIDs {
                let p = try r2.preset(id, year: year)
                count += p.events.count
                if r1.presetIDs.contains(id) {
                    let old = try r1.preset(id, year: year)
                    XCTAssertEqual(p.events, old.events)
                    XCTAssertEqual(p.source, old.source)
                    XCTAssertEqual(p.basis, old.basis)
                }
            }
        }
        XCTAssertEqual(count, 769)
    }

    func testScopeAndAdmission() throws {
        let s = try CalendarPresetSeries.bundled(edition: .r2)
        let ch = try s.preset("ch-federal-only", year: 2027)
        let zh = try s.preset("ch-zh-cantonwide", year: 2027)
        XCTAssertEqual(ch.events.map(\.day), [try day(2027, 8, 1)])
        XCTAssertEqual(zh.events.count, 9)
        XCTAssertEqual(zh.subdivisions, ["CH-ZH"])
        XCTAssertTrue(ch.subdivisions.isEmpty)
        XCTAssertThrowsError(try s.events(presetID: zh.id, in: range(2027))) {
            XCTAssertEqual($0 as? CalendarPresetError, .ruleProjectionNotAdmitted)
        }
        let admitted = try s.events(presetID: zh.id, in: range(2027), admission: .includeRuleProjections)
        XCTAssertEqual(admitted.count, 9)
        XCTAssertTrue(admitted.allSatisfy { $0.basis == .ruleProjection && $0.revision == s.revision })
        let excluded = try day(2027, 1, 2)
        XCTAssertFalse(zh.events.contains { $0.day == excluded })
    }

    func testLawChangeAndNoSubstitution() throws {
        let s = try CalendarPresetSeries.bundled(edition: .r2)
        for year in s.years {
            let it = try s.preset("it-national", year: year)
            XCTAssertEqual(it.events.count, year >= 2026 ? 13 : 12)
            XCTAssertEqual(it.events.contains { $0.id == "saint-francis" }, year >= 2026)
            let dk = try s.preset("dk-national", year: year)
            XCTAssertEqual(dk.events.count, 10)
            XCTAssertFalse(dk.events.contains { $0.id == "great-prayer" || $0.id == "constitution-day" })
            XCTAssertTrue(dk.events.allSatisfy { $0.nominalDay == nil && $0.occurrence == .onDate })
        }
        let it = try s.preset("it-national", year: 2026)
        XCTAssertEqual(it.events.first { $0.id == "saint-francis" }?.day, try day(2026, 10, 4))
    }

    func testNordicDatesAndCollisionPreservation() throws {
        let s = try CalendarPresetSeries.bundled(edition: .r2)
        for id in ["se-national", "fi-national"] {
            let p = try s.preset(id, year: 2027)
            XCTAssertEqual(p.events.first { $0.id == "midsummer" }?.day, try day(2027, 6, 26))
            XCTAssertEqual(p.events.first { $0.id == "all-saints" }?.day, try day(2027, 11, 6))
        }
        let d = try day(2027, 5, 17)
        let values = try s.annotations(presetID: "no-national", in: CivilDateRange(first: d, last: d), admission: .includeRuleProjections)
        XCTAssertEqual(values[d]?.map(\.event.id), ["national-day", "whit-monday"])
        let outside = try CivilDateRange(first: day(2028, 12, 31), last: day(2029, 1, 1))
        XCTAssertThrowsError(try s.events(presetID: "no-national", in: outside, admission: .includeRuleProjections))
    }
}
