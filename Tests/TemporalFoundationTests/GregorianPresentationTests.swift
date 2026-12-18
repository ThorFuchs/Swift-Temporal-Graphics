import XCTest
import TemporalCore
import TemporalFoundation

final class GregorianPresentationTests: XCTestCase {
    private func day(_ y: Int,_ m: Int,_ d: Int) throws -> CivilDate {
        try CivilDate(calendarSystem:.gregorianISO,granule:.day(year:y,month:m,day:d))
    }
    func testLocaleDefaultsAndExplicitOverride() throws {
        XCTAssertEqual(try GregorianPresentation(locale:.enUS).firstWeekday,.sunday)
        XCTAssertEqual(try GregorianPresentation(locale:.enGB).firstWeekday,.monday)
        XCTAssertEqual(try GregorianPresentation(locale:.deDE).firstWeekday,.monday)
        XCTAssertEqual(try GregorianPresentation(locale:.frFR).firstWeekday,.monday)
        XCTAssertEqual(try GregorianPresentation(locale:.deDE,firstWeekday:.sunday).firstWeekday,.sunday)
    }
    func testLocalizedLabelsDoNotChangeCivilIdentity() throws {
        let d=try day(2024,2,29)
        let en=try GregorianPresentation(locale:.enUS).bridge
        let de=try GregorianPresentation(locale:.deDE).bridge
        let fr=try GregorianPresentation(locale:.frFR).bridge
        let a=try en.dayLabels(d), b=try de.dayLabels(d), c=try fr.dayLabels(d)
        XCTAssertEqual(a.number,"29");XCTAssertEqual(b.number,"29");XCTAssertEqual(c.number,"29")
        XCTAssertEqual(a.weekdayLong,"Thursday")
        XCTAssertEqual(b.weekdayLong,"Donnerstag")
        XCTAssertEqual(c.weekdayLong,"jeudi")
        XCTAssertNotEqual(a.fullDate,b.fullDate)
        XCTAssertEqual(try en.weekday(of:d),try de.weekday(of:d))
        XCTAssertEqual(try en.isoWeek(of:d),try fr.isoWeek(of:d))
        XCTAssertTrue(try de.isLocaleWeekend(day(2024,3,2)))
        XCTAssertFalse(try de.isLocaleWeekend(d))
    }
    func testLocalizedRangeAndZoneAreSeparate() throws {
        let bridge=try GregorianPresentation(locale:.deDE).bridge
        let a=try day(2026,12,28),b=try day(2027,1,3)
        let text=try bridge.dayRangeTitle(first:a,last:b)
        XCTAssertTrue(text.contains("2026"));XCTAssertTrue(text.contains("2027"))
        // Same civil identity, different elapsed-day duration in an explicit zone.
        let spring=try day(2024,3,31),fall=try day(2024,10,27)
        XCTAssertEqual(try bridge.hostDayBounds(spring,zoneIdentifier:"Europe/Berlin").duration,23*3600)
        XCTAssertEqual(try bridge.hostDayBounds(fall,zoneIdentifier:"Europe/Berlin").duration,25*3600)
        XCTAssertEqual(try bridge.hostDayBounds(spring,zoneIdentifier:"UTC").duration,24*3600)
        XCTAssertEqual(try bridge.dayLabels(spring).number,"31")
    }
}
