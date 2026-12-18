import Foundation
import TemporalCore

public enum CalendarCatalogError: Error, Equatable, Sendable {
    case missingResource, unsupportedYear, invalidCatalog, unsupportedGranule
}

public enum CalendarCatalogSourceID: String, Decodable, Hashable, Sendable {
    case lunarPhases, seasons, apsides
}

public struct CalendarCatalogSource: Decodable, Hashable, Sendable {
    public let id: CalendarCatalogSourceID
    public let url, credit, reportedTimeLabel, witnessSHA256: String
}

public struct CalendarCatalogManifest: Decodable, Hashable, Sendable {
    public let schemaVersion, firstYear, lastYear, eventCount, lunarCount, seasonCount, apsisCount, bytes: Int
    public let catalogVersion, sha256, representation, retrievedOn: String
    public let sources: [CalendarCatalogSource]
    public struct EdgeWitness: Decodable, Hashable, Sendable {
        public let previousYear, followingYear: Int
        public let lastReportedEvent, firstReportedEvent: String
        public let sources: [String]
    }
    public let edgeWitness: EdgeWitness
}

public struct CalendarProjectedAstronomicalEvent: Hashable, Sendable {
    public let event: AstronomicalEvent
    public let day: AstronomicalDayProjection
}

/// Immutable, offline minute-resolution reference facts, not an ephemeris.
/// Only TemporalAstronomy consumers opt into this bundle. No runtime network.
public struct CalendarEventCatalog: Sendable {
    public static let supportedYears = 2001...2050
    public static let manifestSHA256 = "73951447c9116a68120e54b9144fc562c567f4a7a183ee5a30cfff7408687a4e"
    public let manifest: CalendarCatalogManifest
    private let byYear: [Int: [AstronomicalEvent]]

    private struct Rows: Decodable {
        let schemaVersion: Int
        let events: [[Int]]
    }

    /// The caller supplies SHA-256, with a platform convenience below.
    public static func bundled(sha256: any SnapshotSHA256) throws -> Self {
        let bytes = try bundledBytes()
        return try decode(manifestBytes:bytes.manifest,eventBytes:bytes.events,sha256:sha256)
    }

    static func bundledBytes() throws -> (manifest: Data, events: Data) {
        guard let directory = Bundle.module.url(forResource:"CalendarCatalog",withExtension:nil)
        else { throw CalendarCatalogError.missingResource }
        return try (Data(contentsOf:directory.appendingPathComponent("manifest.json")),
                    Data(contentsOf:directory.appendingPathComponent("events.json")))
    }

    /// Internal for negative qualification with real hashes. Public callers
    /// can only load the release-pinned bundle, not substitute a manifest.
    static func decode(manifestBytes: Data,eventBytes: Data,sha256: any SnapshotSHA256) throws -> Self {
        guard manifestBytes.count <= 16_384,eventBytes.count <= 131_072,
              try sha256.digest(of:manifestBytes) == manifestSHA256
        else { throw AstronomicalError.digestMismatch }
        let manifest = try JSONDecoder().decode(CalendarCatalogManifest.self,from:manifestBytes)
        guard eventBytes.count == manifest.bytes,try sha256.digest(of:eventBytes) == manifest.sha256
        else { throw AstronomicalError.digestMismatch }
        guard manifest.schemaVersion == 1,manifest.catalogVersion == "espenak-calendar-2001-2050-r1",
              manifest.firstYear == supportedYears.lowerBound,manifest.lastYear == supportedYears.upperBound,
              manifest.representation == "transcribedPublishedTables",
              manifest.eventCount == 2774,manifest.lunarCount == 2474,manifest.seasonCount == 200,manifest.apsisCount == 100,
              manifest.sources.map(\.id) == [.lunarPhases,.seasons,.apsides]
        else { throw CalendarCatalogError.invalidCatalog }
        let rows = try JSONDecoder().decode(Rows.self,from:eventBytes)
        guard rows.schemaVersion == 1,rows.events.count == manifest.eventCount
        else { throw CalendarCatalogError.invalidCatalog }
        let orbitKinds = EarthOrbitEvent.allCases
        let orbitMonths = [1,3,6,7,9,12]
        var byYear: [Int:[AstronomicalEvent]] = [:]
        var last: [Int]?,lastPhase: PrincipalLunarPhase?
        var lunarCount = 0,seasonCount = 0,apsisCount = 0
        for row in rows.events {
            guard row.count == 6,supportedYears.contains(row[0]),(0...9).contains(row[5]),
                  last.map({ $0.lexicographicallyPrecedes(row) }) ?? true
            else { throw CalendarCatalogError.invalidCatalog }
            let y = row[0],m = row[1],d = row[2],h = row[3],minute = row[4],code = row[5]
            let kind: AstronomicalEventKind
            if let phase = PrincipalLunarPhase(rawValue:code) {
                guard lastPhase.map({ $0.following == phase }) ?? true
                else { throw AstronomicalError.invalidSequence }
                lastPhase = phase; lunarCount += 1
                kind = .lunarPhase(phase)
            } else {
                let index = code-4
                guard m == orbitMonths[index] else { throw AstronomicalError.invalidPhenomenon }
                let orbit = orbitKinds[index]
                if orbit == .perihelion || orbit == .aphelion { apsisCount += 1 }
                else { seasonCount += 1 }
                kind = .earthOrbit(orbit)
            }
            let date = try CivilDate(calendarSystem:.gregorianISO,granule:.day(year:y,month:m,day:d))
            let timestamp = try AstronomicalTimestamp(date:date,time:CivilTime(hour:h,minute:minute),scale:.universalTimeUnspecified)
            byYear[y,default:[]].append(AstronomicalEvent(kind:kind,timestamp:timestamp))
            last = row
        }
        guard lunarCount == manifest.lunarCount,seasonCount == manifest.seasonCount,apsisCount == manifest.apsisCount
        else { throw CalendarCatalogError.invalidCatalog }
        for y in supportedYears {
            guard let events = byYear[y],(55...56).contains(events.count),
                  events.compactMap({ e -> EarthOrbitEvent? in
                      if case let .earthOrbit(k) = e.kind { return k }; return nil
                  }) == orbitKinds
            else { throw CalendarCatalogError.invalidCatalog }
        }
        return Self(manifest:manifest,byYear:byYear)
    }

    #if canImport(CryptoKit)
    @available(macOS 10.15, iOS 13, tvOS 13, watchOS 6, *)
    public static func bundled() throws -> Self {
        try bundled(sha256:AppleSnapshotSHA256())
    }
    #endif

    /// Citation associated with the event category; all event times remain
    /// source-reported UT/GMT minute labels. The manifest carries full credits.
    public func source(for kind: AstronomicalEventKind) -> CalendarCatalogSource? {
        let id: CalendarCatalogSourceID
        switch kind {
        case .lunarPhase: id = .lunarPhases
        case .earthOrbit(.perihelion),.earthOrbit(.aphelion): id = .apsides
        case .earthOrbit: id = .seasons
        }
        return manifest.sources.first { $0.id == id }
    }

    public func events(inSourceYear year: Int) throws -> [AstronomicalEvent] {
        guard let events = byYear[year] else { throw CalendarCatalogError.unsupportedYear }
        return events
    }

    /// Select by the nominal displayed calendar date, not by source year.
    /// Search adjacent years to catch zone-induced crossings at New Year.
    /// The admitted edge witnesses contain no events close enough outside
    /// 2001–2050 to project into the covered years at a civil zone offset.
    /// The result is in source chronology, not a physical instant ordering.
    public func projectedEvents(inCivilYear year: Int, policy: AstronomicalDayPolicy) throws -> [CalendarProjectedAstronomicalEvent] {
        guard Self.supportedYears.contains(year) else { throw CalendarCatalogError.unsupportedYear }
        var result: [CalendarProjectedAstronomicalEvent] = []
        for sourceYear in (year-1)...(year+1) {
            for event in byYear[sourceYear] ?? [] {
                let day = try AstronomicalCalendarBridge.project(event.timestamp,policy:policy)
                if case let .day(y,_,_) = day.date.granule,y == year {
                    result.append(CalendarProjectedAstronomicalEvent(event:event,day:day))
                }
            }
        }
        return result
    }

    /// Day, month, quarter and year admission only. Fiscal periods and ISO
    /// weeks keep their own existing projection APIs rather than being guessed.
    public func projectedEvents(in date: CivilDate, policy: AstronomicalDayPolicy) throws -> [CalendarProjectedAstronomicalEvent] {
        let year: Int
        switch date.granule {
        case let .day(y,_,_),let .month(y,_),let .quarter(y,_),let .year(y): year = y
        default: throw CalendarCatalogError.unsupportedGranule
        }
        return try projectedEvents(inCivilYear:year,policy:policy).filter { entry in
            guard case let .day(y,m,d) = entry.day.date.granule else { return false }
            switch date.granule {
            case let .day(a,b,c): return y == a && m == b && d == c
            case let .month(a,b): return y == a && m == b
            case let .quarter(a,b): return y == a && (m-1)/3+1 == b
            case let .year(a): return y == a
            default: return false
            }
        }
    }
}
