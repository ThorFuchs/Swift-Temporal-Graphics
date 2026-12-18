import Foundation
import XCTest
import TemporalCore
@testable import TemporalAstronomy

final class CalendarCatalogTests: XCTestCase {
    private var hasher: any SnapshotSHA256 {
        #if canImport(CryptoKit)
        if #available(macOS 10.15, iOS 13, tvOS 13, watchOS 6, *) { return AppleSnapshotSHA256() }
        fatalError("Qualification requires CryptoKit availability")
        #elseif os(Linux)
        return LinuxTestSHA256()
        #else
        fatalError("Qualification requires a SHA256 witness")
        #endif
    }

    private func day(_ y: Int,_ m: Int,_ d: Int) throws -> CivilDate {
        try CivilDate(calendarSystem:.gregorianISO,granule:.day(year:y,month:m,day:d))
    }

    func testAllFiftyYearsAndProvenance() throws {
        let catalog = try CalendarEventCatalog.bundled(sha256:hasher)
        XCTAssertEqual(catalog.manifest.eventCount,2774)
        XCTAssertEqual(catalog.manifest.lunarCount,2474)
        XCTAssertEqual(catalog.manifest.seasonCount,200)
        XCTAssertEqual(catalog.manifest.apsisCount,100)
        XCTAssertEqual(catalog.manifest.bytes,56551)
        XCTAssertEqual(catalog.manifest.sources.count,3)
        var count = 0
        for y in CalendarEventCatalog.supportedYears {
            let events = try catalog.events(inSourceYear:y)
            XCTAssertTrue((55...56).contains(events.count))
            XCTAssertEqual(try catalog.projectedEvents(inCivilYear:y,policy:.sourceReportedDate).map(\.event),events)
            for e in events {
                XCTAssertEqual(e.timestamp.scale,.universalTimeUnspecified)
                XCTAssertNotNil(catalog.source(for:e.kind))
            }
            count += events.count
        }
        XCTAssertEqual(count,2774)
        XCTAssertEqual(try catalog.events(inSourceYear:2001).first?.timestamp.date,try day(2001,1,2))
        XCTAssertEqual(try catalog.events(inSourceYear:2050).last?.timestamp.date,try day(2050,12,28))
        XCTAssertThrowsError(try catalog.events(inSourceYear:2000))
        XCTAssertThrowsError(try catalog.events(inSourceYear:2051))
    }

    func testCivilProjectionIncludesAdjacentSourceYear() throws {
        let catalog = try CalendarEventCatalog.bundled(sha256:hasher)
        let policy = AstronomicalDayPolicy.approximateUTAsUTC(zoneIdentifier:"Pacific/Kiritimati")
        let january = try catalog.projectedEvents(in:day(2031,1,1),policy:policy)
        let entry = try XCTUnwrap(january.first { $0.event.kind == .lunarPhase(.firstQuarter) })
        XCTAssertEqual(entry.event.timestamp.date,try day(2030,12,31))
        XCTAssertEqual(entry.day.date,try day(2031,1,1))
        XCTAssertEqual(entry.day.policy,policy)
        XCTAssertEqual(catalog.source(for:entry.event.kind)?.id,.lunarPhases)
        let berlin = try catalog.projectedEvents(in:day(2026,6,30),policy:.approximateUTAsUTC(zoneIdentifier:"Europe/Berlin"))
        let full = try XCTUnwrap(berlin.first { $0.event.kind == .lunarPhase(.fullMoon) })
        XCTAssertEqual(full.event.timestamp.date,try day(2026,6,29))
        XCTAssertEqual(full.event.timestamp.time.minute,57)
        XCTAssertThrowsError(try catalog.projectedEvents(inCivilYear:2026,policy:.utcReportedMinute(zoneIdentifier:"UTC")))
        XCTAssertThrowsError(try catalog.projectedEvents(inCivilYear:2051,policy:policy))
        XCTAssertThrowsError(try catalog.projectedEvents(inCivilYear:2026,policy:.approximateUTAsUTC(zoneIdentifier:"No/Such_Zone")))
    }

    func testPeriodQueriesAndEdgeCoverage() throws {
        let catalog = try CalendarEventCatalog.bundled(sha256:hasher)
        for y in [2001,2050] {
            let projected = try catalog.projectedEvents(inCivilYear:y,policy:.approximateUTAsUTC(zoneIdentifier:"Pacific/Kiritimati"))
            XCTAssertEqual(projected.count,try catalog.events(inSourceYear:y).count)
        }
        let q = try CivilDate(calendarSystem:.gregorianISO,granule:.quarter(year:2026,quarter:1))
        let rows = try catalog.projectedEvents(in:q,policy:.sourceReportedDate)
        XCTAssertTrue(rows.contains { $0.event.kind == .earthOrbit(.marchEquinox) })
        XCTAssertTrue(rows.contains { $0.event.kind == .earthOrbit(.perihelion) })
        XCTAssertFalse(rows.contains { $0.event.kind == .earthOrbit(.juneSolstice) })
        let feb = try CivilDate(calendarSystem:.gregorianISO,granule:.month(year:2026,month:2))
        XCTAssertEqual(try catalog.projectedEvents(in:feb,policy:.sourceReportedDate).count,4)
        let week = try CivilDate(calendarSystem:.gregorianISO,granule:.week(weekYear:2026,week:1))
        XCTAssertThrowsError(try catalog.projectedEvents(in:week,policy:.sourceReportedDate))
    }

    func testPinnedManifestRefusesUntrustedBytes() throws {
        let bytes = try CalendarEventCatalog.bundledBytes()
        XCTAssertThrowsError(try CalendarEventCatalog.decode(manifestBytes:Data("{}".utf8),eventBytes:bytes.events,sha256:hasher)) {
            XCTAssertEqual($0 as? AstronomicalError,.digestMismatch)
        }
        var changed = bytes.events
        changed[changed.startIndex] ^= 1
        XCTAssertThrowsError(try CalendarEventCatalog.decode(manifestBytes:bytes.manifest,eventBytes:changed,sha256:hasher)) {
            XCTAssertEqual($0 as? AstronomicalError,.digestMismatch)
        }
    }
}
