import Foundation
import XCTest
import TemporalCore
import TemporalAstronomy

#if os(Linux)
/// Test-only platform SHA-256 witness; the production module owns no process/IO.
private struct LinuxTestSHA256: SnapshotSHA256 {
    func digest(of bytes: Data) throws -> String {
        let p=Process(),input=Pipe(),output=Pipe()
        p.executableURL=URL(fileURLWithPath:"/usr/bin/sha256sum")
        p.standardInput=input; p.standardOutput=output
        try p.run()
        try input.fileHandleForWriting.write(contentsOf:bytes)
        try input.fileHandleForWriting.close()
        let result=output.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        guard p.terminationStatus == 0,let digest=String(data:result,encoding:.utf8)?.split(separator:" ").first
        else { throw AstronomicalError.invalidDigest }
        return String(digest)
    }
}
#endif

final class AstronomyTests: XCTestCase {
    private var hasher: any SnapshotSHA256 {
        #if canImport(CryptoKit)
        if #available(macOS 10.15, iOS 13.0, tvOS 13.0, watchOS 6.0, *) {
            return AppleSnapshotSHA256()
        }
        fatalError("Qualification requires CryptoKit availability or a test digest provider")
        #elseif os(Linux)
        return LinuxTestSHA256()
        #else
        fatalError("Qualification requires an actual SHA-256 provider")
        #endif
    }
    private struct Manifest: Decodable { let fixtures: [Fixture] }
    private struct Fixture: Decodable {
        let file,kind,apiVersion,retrievedOn,representation,sha256,queryURL,reportedScale: String
        let year: Int
    }
    private struct Registry: Decodable {
        let referenceCommit,referenceHeaderBlob,libraryVersion,documentationVersion: String
        let entries: [Entry]
    }
    private struct Entry: Decodable { let symbol,swiftCase,displayName: String;let id: Int }
    private func data(_ name: String) throws -> Data {
        try Data(contentsOf:XCTUnwrap(Bundle.module.url(forResource:name,withExtension:nil,subdirectory:"Fixtures")))
    }
    private func day(_ y: Int,_ m: Int,_ d: Int) throws -> CivilDate {
        try CivilDate(calendarSystem:.gregorianISO,granule:.day(year:y,month:m,day:d))
    }
    private func timestamp(_ y: Int,_ m: Int,_ d: Int,_ h: Int,_ minute: Int,
                           _ scale: AstronomicalTimeScale = .universalTimeUnspecified) throws -> AstronomicalTimestamp {
        try AstronomicalTimestamp(date:day(y,m,d),time:CivilTime(hour:h,minute:minute),scale:scale)
    }
    private func source(_ kind: USNOAnnualKind,digest: String,year: Int = 2026,version: String = "4.0.1") throws -> USNOAnnualSource {
        try USNOAnnualSource(kind:kind,year:year,apiVersion:version,retrievedOn:day(2026,12,16),
            representation:.transcribedReferenceFixture,sha256:digest)
    }
    private func fixture(_ kind: USNOAnnualKind) throws -> (USNOAnnualSource,Data) {
        let m=try JSONDecoder().decode(Manifest.self,from:data("usno-manifest.json"))
        let f=try XCTUnwrap(m.fixtures.first { $0.kind == kind.rawValue })
        let s=try source(kind,digest:f.sha256,year:f.year,version:f.apiVersion)
        XCTAssertEqual(s.queryURL,f.queryURL)
        XCTAssertEqual(s.representation.rawValue,f.representation)
        XCTAssertEqual(f.retrievedOn,"2026-12-16")
        XCTAssertEqual(f.reportedScale,AstronomicalTimeScale.universalTimeUnspecified.rawValue)
        return (s,try data(f.file))
    }
    private func snapshot(_ kind: USNOAnnualKind) throws -> AstronomicalAnnualSnapshot {
        let (s,b)=try fixture(kind)
        return try USNOAnnualImporter.decode(b,source:s,sha256:hasher)
    }

    func testUSNOAnnualReferenceFixtures() throws {
        let moon=try snapshot(.lunarPhases)
        XCTAssertEqual(moon.events.count,50)
        XCTAssertEqual(moon.events.first?.kind,.lunarPhase(.fullMoon))
        XCTAssertEqual(moon.events.first?.timestamp,try timestamp(2026,1,3,10,3))
        XCTAssertEqual(moon.events.last?.kind,.lunarPhase(.lastQuarter))
        XCTAssertEqual(moon.events.last?.timestamp,try timestamp(2026,12,30,18,59))
        XCTAssertEqual(moon.events.filter{$0.kind == .lunarPhase(.fullMoon)}.count,13)
        XCTAssertTrue(moon.events.contains(AstronomicalEvent(kind:.lunarPhase(.fullMoon),timestamp:try timestamp(2026,6,29,23,56))))
        let orbit=try snapshot(.earthOrbit)
        XCTAssertEqual(orbit.events.count,6)
        XCTAssertEqual(orbit.events.map(\.kind),EarthOrbitEvent.allCases.map({ AstronomicalEventKind.earthOrbit($0) }))
        XCTAssertEqual(orbit.events[1].timestamp,try timestamp(2026,3,20,14,46))
        XCTAssertEqual(orbit.events[4].timestamp,try timestamp(2026,9,23,0,5))
        XCTAssertEqual(orbit.events[5].timestamp,try timestamp(2026,12,21,20,50))
    }

    func testDigestAndProvenanceFailClosed() throws {
        let (s,b)=try fixture(.lunarPhases)
        XCTAssertEqual(try hasher.digest(of:b),s.sha256)
        var changed=b;changed.append(0x20)
        XCTAssertThrowsError(try USNOAnnualImporter.decode(changed,source:s,sha256:hasher)) {
            XCTAssertEqual($0 as? AstronomicalError,.digestMismatch)
        }
        XCTAssertThrowsError(try source(.lunarPhases,digest:"abc"))
        XCTAssertThrowsError(try source(.lunarPhases,digest:String(repeating:"a",count:64),year:1699))
        XCTAssertThrowsError(try source(.lunarPhases,digest:String(repeating:"a",count:64),version:"4.0.2"))
        XCTAssertThrowsError(try AstronomicalTimestamp(date:day(2026,12,16),time:CivilTime(hour:12),scale:.utc))
        XCTAssertThrowsError(try AstronomicalTimestamp(date:CivilDate(calendarSystem:.gregorianISO,granule:.year(2026)),
            time:CivilTime(hour:12,minute:0),scale:.utc))
    }

    private func mutate(_ kind: USNOAnnualKind,_ edit: (inout [String:Any])->Void) throws {
        let (_,b)=try fixture(kind)
        var object=try XCTUnwrap(JSONSerialization.jsonObject(with:b) as? [String:Any])
        edit(&object)
        let bytes=try JSONSerialization.data(withJSONObject:object,options:[.sortedKeys])
        let s=try source(kind,digest:hasher.digest(of:bytes))
        XCTAssertThrowsError(try USNOAnnualImporter.decode(bytes,source:s,sha256:hasher))
    }

    func testAnnualAdmissionRejectsFalseOrMalformedData() throws {
        try mutate(.lunarPhases) { $0["numphases"]=49 }
        try mutate(.lunarPhases) { $0["apiversion"]="9.0.0" }
        try mutate(.lunarPhases) { $0["year"]=2027 }
        try mutate(.lunarPhases) { $0["error"]="upstream unavailable" }
        try mutate(.lunarPhases) {
            var rows=$0["phasedata"] as! [[String:Any]]
            rows[1]["time"]="24:00";$0["phasedata"]=rows
        }
        try mutate(.lunarPhases) {
            var rows=$0["phasedata"] as! [[String:Any]]
            rows[1]=rows[0];$0["phasedata"]=rows
        }
        try mutate(.lunarPhases) {
            var rows=$0["phasedata"] as! [[String:Any]]
            rows[10]["day"]=31;rows[10]["month"]=2;$0["phasedata"]=rows
        }
        try mutate(.lunarPhases) {
            var rows=$0["phasedata"] as! [[String:Any]]
            rows[2]["phase"]="Waning Crescent";$0["phasedata"]=rows
        }
        try mutate(.lunarPhases) {
            var rows=$0["phasedata"] as! [[String:Any]]
            rows[2]["phase"]="Full Moon";$0["phasedata"]=rows
        }
        try mutate(.earthOrbit) { $0["dst"]=true }
        try mutate(.earthOrbit) { $0["tz"]=1 }
        try mutate(.earthOrbit) {
            var rows=$0["data"] as! [[String:Any]]
            rows[1]["phenom"]="Solstice";$0["data"]=rows
        }
        try mutate(.earthOrbit) {
            var rows=$0["data"] as! [[String:Any]]
            rows.removeLast();$0["data"]=rows
        }
    }

    func testExplicitDayProjectionAndZoneBoundaries() throws {
        let t=try timestamp(2026,6,29,23,56)
        XCTAssertEqual(try AstronomicalCalendarBridge.project(t,policy:.sourceReportedDate).date,try day(2026,6,29))
        let berlin=try AstronomicalCalendarBridge.project(t,policy:.approximateUTAsUTC(zoneIdentifier:"Europe/Berlin"))
        XCTAssertEqual(berlin.date,try day(2026,6,30)); XCTAssertEqual(berlin.original,t)
        let pacific=try AstronomicalCalendarBridge.project(try timestamp(2026,9,23,0,5),policy:.approximateUTAsUTC(zoneIdentifier:"America/Los_Angeles"))
        XCTAssertEqual(pacific.date,try day(2026,9,22))
        let utc=try timestamp(2026,12,31,23,59,.utc)
        XCTAssertEqual(try AstronomicalCalendarBridge.project(utc,policy:.utcReportedMinute(zoneIdentifier:"Asia/Tokyo")).date,try day(2027,1,1))
        XCTAssertThrowsError(try AstronomicalCalendarBridge.project(t,policy:.utcReportedMinute(zoneIdentifier:"Europe/Berlin")))
        XCTAssertThrowsError(try AstronomicalCalendarBridge.project(utc,policy:.approximateUTAsUTC(zoneIdentifier:"Europe/Berlin")))
        XCTAssertThrowsError(try AstronomicalCalendarBridge.project(utc,policy:.utcReportedMinute(zoneIdentifier:"No/Such_Zone")))
        XCTAssertThrowsError(try AstronomicalCalendarBridge.project(timestamp(2026,1,1,12,0,.tt),policy:.utcReportedMinute(zoneIdentifier:"UTC")))
    }

    func testSiderealRegistryAndChoiceAreExplicit() throws {
        let r=try JSONDecoder().decode(Registry.self,from:data("sidereal-registry.json"))
        XCTAssertEqual(r.referenceCommit,SiderealConvention.referenceCommit)
        XCTAssertEqual(r.referenceHeaderBlob,SiderealConvention.referenceHeaderBlob)
        XCTAssertEqual(r.libraryVersion,"2.10.04"); XCTAssertEqual(r.documentationVersion,"3.01.00")
        XCTAssertEqual(r.entries.count,47)
        XCTAssertEqual(SiderealConvention.allCases.map(\.rawValue),Array(0...46))
        for (c,row) in zip(SiderealConvention.allCases,r.entries) {
            XCTAssertEqual(c.rawValue,row.id); XCTAssertEqual(c.providerSymbol,row.symbol); XCTAssertEqual(c.displayName,row.displayName)
            XCTAssertEqual(String(describing:c),row.swiftCase)
        }
        XCTAssertEqual(SiderealConvention.lahiri1940.providerSymbol,"SE_SIDM_LAHIRI_1940")
        XCTAssertNil(SiderealConvention(rawValue:47));XCTAssertNil(SiderealConvention(rawValue:255))
        XCTAssertEqual(SiderealConvention.allCases.filter(\.isStandardEquinox),[.j2000,.j1900,.b1950])
        XCTAssertEqual(CelestialProjectionSelection.defaultSelection.resolved,.iauConstellations)
        XCTAssertEqual(CelestialProjectionSelection.automatic(.tropicalZodiac).resolved,.zodiac(.tropicalEclipticOfDate))
        XCTAssertEqual(CelestialProjectionSelection.automatic(.westernSidereal).resolved,.zodiac(.sidereal(.faganBradley,method:.providerDefined)))
        XCTAssertEqual(CelestialProjectionSelection.automatic(.indianSidereal).resolved,.zodiac(.sidereal(.lahiri,method:.providerDefined)))
        for c in SiderealConvention.allCases {
            let mode=CelestialProjection.zodiac(.sidereal(c,method:.providerDefined))
            XCTAssertEqual(CelestialProjectionSelection.explicit(mode).resolved,mode)
        }
        XCTAssertEqual(IAUConstellation.allCases.count,88)
        XCTAssertEqual(Set(IAUConstellation.allCases.map(\.rawValue)).count,88)
        XCTAssertEqual(IAUConstellation.conventionalSolarPath.count,13)
        XCTAssertTrue(IAUConstellation.conventionalSolarPath.contains(.ophiuchus))
        XCTAssertEqual(ZodiacSector.allCases.count,12)
        XCTAssertNil(IAUConstellation(rawValue:"OPH"))
    }

    func testExactSectorBoundariesAndUncertainty() throws {
        let ref=ZodiacReference.tropicalEclipticOfDate
        let other=ZodiacReference.sidereal(.lahiri,method:.providerDefined)
        let width=ZodiacLongitude.sectorWidth
        for sign in ZodiacSector.allCases {
            let lower=Int64(sign.rawValue)*width
            let a=try ZodiacLongitude(microarcseconds:lower,uncertaintyMicroarcseconds:0,reference:ref)
            XCTAssertEqual(try a.certainSector(in:ref),sign)
            let b=try ZodiacLongitude(microarcseconds:lower+width-1,uncertaintyMicroarcseconds:1,reference:ref)
            XCTAssertEqual(try b.nominalSector(in:ref),sign)
            XCTAssertThrowsError(try b.certainSector(in:ref))
            XCTAssertThrowsError(try a.nominalSector(in:other))
        }
        let crossing=try ZodiacLongitude(microarcseconds:0,uncertaintyMicroarcseconds:1,reference:ref)
        XCTAssertThrowsError(try crossing.certainSector(in:ref))
        let unknown=try ZodiacLongitude(microarcseconds:width/2,reference:ref)
        XCTAssertThrowsError(try unknown.certainSector(in:ref))
        let safe=try ZodiacLongitude(microarcseconds:width/2,uncertaintyMicroarcseconds:1,reference:ref)
        XCTAssertEqual(try safe.certainSector(in:ref),.aries)
        XCTAssertThrowsError(try ZodiacLongitude(microarcseconds:-1,reference:ref))
        XCTAssertThrowsError(try ZodiacLongitude(microarcseconds:ZodiacLongitude.fullCircle,reference:ref))
        XCTAssertThrowsError(try ZodiacLongitude(microarcseconds:0,uncertaintyMicroarcseconds:-1,reference:ref))
    }
}
