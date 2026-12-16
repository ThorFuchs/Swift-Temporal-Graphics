import Foundation
import XCTest
import TemporalCore
@testable import TemporalAstronomy

final class SolarCatalogTests: XCTestCase {
    private var hasher: any SnapshotSHA256 {
        #if canImport(CryptoKit)
        if #available(macOS 10.15, iOS 13, tvOS 13, watchOS 6, *) { return AppleSnapshotSHA256() }
        fatalError("CryptoKit required")
        #elseif os(Linux)
        return LinuxTestSHA256()
        #else
        fatalError("SHA256 witness required")
        #endif
    }

    private func date(_ granule: DateGranule) throws -> CivilDate {
        try CivilDate(calendarSystem:.gregorianISO,granule:granule)
    }

    func testFiftyYearsAndDistinctDomains() throws {
        let c = try SolarIngressCatalog.bundled(sha256:hasher)
        var count = 0
        for p in SolarIngressCatalog.availableProjections {
            for y in SolarIngressCatalog.supportedYears {
                let rows = try c.transitions(inSourceYear:y,projection:p)
                XCTAssertEqual(rows.count,p == .iauConstellations ? 13 : 12)
                XCTAssertEqual(Set(rows.map(\.destination)).count,rows.count)
                XCTAssertTrue(rows.allSatisfy { $0.projection == p && $0.timestamp.scale == .utc })
                XCTAssertEqual(try c.projectedTransitions(in:date(.year(y)),projection:p,policy:.sourceReportedDate).map(\.ingress),rows)
                count += rows.count
            }
            XCTAssertFalse(try c.provenance(for:p).method.isEmpty)
        }
        XCTAssertEqual(count,2450)
        let iau = try c.transitions(inSourceYear:2026,projection:.iauConstellations)
        XCTAssertTrue(iau.contains { $0.destination == .constellation(.ophiuchus) })
        let tropical = try c.transitions(inSourceYear:2026,projection:.zodiac(.tropicalEclipticOfDate))
        XCTAssertTrue(tropical.allSatisfy { if case .zodiac = $0.destination { return true }; return false })
    }

    func testExplicitAvailabilityAndPolicies() throws {
        let c = try SolarIngressCatalog.bundled(sha256:hasher)
        let purposes: [CelestialPurpose] = [.generalAstronomy,.tropicalZodiac,.westernSidereal,.indianSidereal]
        for purpose in purposes {
            XCTAssertTrue(SolarIngressCatalog.isAvailable(CelestialProjectionSelection.automatic(purpose).resolved))
        }
        let unsupported = CelestialProjection.zodiac(.sidereal(.raman,method:.providerDefined))
        XCTAssertFalse(SolarIngressCatalog.isAvailable(unsupported))
        XCTAssertThrowsError(try c.transitions(inSourceYear:2026,projection:unsupported))
        XCTAssertThrowsError(try c.transitions(inSourceYear:2051,projection:.iauConstellations))
        XCTAssertThrowsError(try c.projectedTransitions(in:date(.year(2026)),projection:.iauConstellations,
                             policy:.approximateUTAsUTC(zoneIdentifier:"Europe/Berlin")))
        XCTAssertThrowsError(try c.projectedTransitions(in:date(.week(weekYear:2026,week:2)),projection:.iauConstellations,
                             policy:.sourceReportedDate))
        let nov = try c.projectedTransitions(in:date(.month(year:2026,month:11)),projection:.iauConstellations,
                                            policy:.utcReportedMinute(zoneIdentifier:"Europe/Berlin"))
        XCTAssertTrue(nov.contains { $0.ingress.destination == .constellation(.ophiuchus) })
        XCTAssertThrowsError(try SolarIngressCatalog.decode(Data("{}".utf8),sha256:hasher))
    }
}
