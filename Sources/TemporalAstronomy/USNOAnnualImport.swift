import Foundation
import TemporalCore
#if canImport(CryptoKit)
import CryptoKit
#endif

public enum USNOAnnualKind: String, Hashable, Sendable {
    case lunarPhases, earthOrbit
}

/// Distinguish reference transcriptions from the actual bytes of an API response.
public enum SnapshotRepresentation: String, Hashable, Sendable {
    case originalAPIBytes, transcribedReferenceFixture
}

/// Authenticity is not asserted by a hash. The importer checks bytes against
/// this independently trusted manifest; it does not fetch or trust a network.
public struct USNOAnnualSource: Hashable, Sendable {
    public let kind: USNOAnnualKind
    public let year: Int
    public let apiVersion: String
    public let retrievedOn: CivilDate
    public let representation: SnapshotRepresentation
    public let sha256: String
    public var queryURL: String {
        switch kind {
        case .lunarPhases: "https://aa.usno.navy.mil/api/moon/phases/year?year=\(year)"
        case .earthOrbit: "https://aa.usno.navy.mil/api/seasons?year=\(year)"
        }
    }

    public init(kind: USNOAnnualKind,year: Int,apiVersion: String,retrievedOn: CivilDate,
                representation: SnapshotRepresentation,sha256: String) throws {
        guard (1700...2100).contains(year) else { throw AstronomicalError.invalidAnnualYear }
        guard apiVersion == "4.0.1" else { throw AstronomicalError.unsupportedSourceVersion }
        guard retrievedOn.granule.kind == .day else { throw AstronomicalError.invalidProvenance }
        guard sha256.utf8.count == 64,sha256.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) })
        else { throw AstronomicalError.invalidDigest }
        self.kind = kind; self.year = year; self.apiVersion = apiVersion
        self.retrievedOn = retrievedOn; self.representation = representation; self.sha256 = sha256
    }
}

public protocol SnapshotSHA256: Sendable {
    func digest(of bytes: Data) throws -> String
}
#if canImport(CryptoKit)
@available(macOS 10.15, iOS 13.0, tvOS 13.0, watchOS 6.0, *)
public struct AppleSnapshotSHA256: SnapshotSHA256 {
    public init() {}
    public func digest(of bytes: Data) -> String {
        SHA256.hash(data:bytes).map { String(format:"%02x",$0) }.joined()
    }
}
#endif

/// Construction is internal, so public snapshots enter via checked import.
public struct AstronomicalAnnualSnapshot: Hashable, Sendable {
    public let source: USNOAnnualSource
    public let events: [AstronomicalEvent]
    init(source: USNOAnnualSource,events: [AstronomicalEvent]) {
        self.source = source; self.events = events
    }
}

public enum USNOAnnualImporter {
    private struct MoonResponse: Decodable {
        let apiversion: String
        let year,numphases: Int
        let phasedata: [MoonRow]
    }
    private struct MoonRow: Decodable {
        let year,month,day: Int
        let phase,time: String
    }
    private struct OrbitResponse: Decodable {
        let apiversion: String
        let year: Int
        let tz: Double
        let dst: Bool
        let data: [OrbitRow]
    }
    private struct OrbitRow: Decodable {
        let year,month,day: Int
        let phenom,time: String
    }

    /// Maximum 128 KiB per annual payload; no implicit network or clock I/O.
    public static func decode(_ bytes: Data,source: USNOAnnualSource,
                              sha256: any SnapshotSHA256) throws -> AstronomicalAnnualSnapshot {
        guard !bytes.isEmpty,bytes.count <= 131_072 else { throw AstronomicalError.invalidResponse }
        guard try sha256.digest(of:bytes) == source.sha256 else { throw AstronomicalError.digestMismatch }
        guard let object = try JSONSerialization.jsonObject(with:bytes) as? [String:Any],
              object["error"] == nil else { throw AstronomicalError.invalidResponse }
        let decoder=JSONDecoder()
        let events: [AstronomicalEvent]
        switch source.kind {
        case .lunarPhases:
            let response = try decoder.decode(MoonResponse.self,from:bytes)
            try validateHeader(response.apiversion,response.year,source)
            guard response.numphases == response.phasedata.count,(48...51).contains(response.numphases)
            else { throw AstronomicalError.invalidSequence }
            events = try response.phasedata.map { row in
                let phase: PrincipalLunarPhase
                switch row.phase {
                case "New Moon": phase = .newMoon
                case "First Quarter": phase = .firstQuarter
                case "Full Moon": phase = .fullMoon
                case "Last Quarter": phase = .lastQuarter
                default: throw AstronomicalError.invalidPhenomenon
                }
                return AstronomicalEvent(kind:.lunarPhase(phase),timestamp:try timestamp(row.year,row.month,row.day,row.time,
                    source:source,scale:.universalTimeUnspecified))
            }
            try validateMoon(events,year:source.year)
        case .earthOrbit:
            let response = try decoder.decode(OrbitResponse.self,from:bytes)
            try validateHeader(response.apiversion,response.year,source)
            guard response.tz == 0,!response.dst,response.data.count == 6 else { throw AstronomicalError.invalidResponse }
            events = try response.data.map { row in
                let kind: EarthOrbitEvent
                switch (row.phenom,row.month) {
                case ("Perihelion",1): kind = .perihelion
                case ("Equinox",3): kind = .marchEquinox
                case ("Solstice",6): kind = .juneSolstice
                case ("Aphelion",7): kind = .aphelion
                case ("Equinox",9): kind = .septemberEquinox
                case ("Solstice",12): kind = .decemberSolstice
                default: throw AstronomicalError.invalidPhenomenon
                }
                return AstronomicalEvent(kind:.earthOrbit(kind),timestamp:try timestamp(row.year,row.month,row.day,row.time,
                    source:source,scale:.universalTimeUnspecified))
            }
            guard events.map(\.kind) == EarthOrbitEvent.allCases.map({ AstronomicalEventKind.earthOrbit($0) })
            else { throw AstronomicalError.invalidSequence }
            try validateChronological(events)
        }
        return AstronomicalAnnualSnapshot(source:source,events:events)
    }

    private static func validateHeader(_ version: String,_ year: Int,_ source: USNOAnnualSource) throws {
        guard version == source.apiVersion else { throw AstronomicalError.unsupportedSourceVersion }
        guard year == source.year else { throw AstronomicalError.invalidAnnualYear }
    }

    private static func timestamp(_ year: Int,_ month: Int,_ day: Int,_ hhmm: String,
                                  source: USNOAnnualSource,scale: AstronomicalTimeScale) throws -> AstronomicalTimestamp {
        guard year == source.year else { throw AstronomicalError.invalidAnnualYear }
        let b=Array(hhmm.utf8)
        guard b.count == 5,b[2] == 58,[b[0],b[1],b[3],b[4]].allSatisfy({ (48...57).contains($0) })
        else { throw AstronomicalError.expectedMinute }
        let hour=Int(b[0]-48)*10+Int(b[1]-48),minute=Int(b[3]-48)*10+Int(b[4]-48)
        return try AstronomicalTimestamp(date:CivilDate(calendarSystem:.gregorianISO,granule:.day(year:year,month:month,day:day)),
            time:CivilTime(hour:hour,minute:minute),scale:scale)
    }

    // Only the already-validated within-year nominal civil-minute coordinates
    // are compared; this is not SI elapsed time or a cross-scale operation.
    private static func minuteInYear(_ t: AstronomicalTimestamp) throws -> Int {
        guard case let .day(y,m,d) = t.date.granule,let minute=t.time.minute
        else { throw AstronomicalError.expectedDay }
        let counts=[31,CivilDate.isLeapYear(y) ? 29:28,31,30,31,30,31,31,30,31,30,31]
        return (counts.prefix(m-1).reduce(0,+)+d-1)*1440+t.time.hour*60+minute
    }

    private static func validateChronological(_ events: [AstronomicalEvent]) throws {
        let ticks=try events.map { try minuteInYear($0.timestamp) }
        guard zip(ticks,ticks.dropFirst()).allSatisfy({ $0.0 < $0.1 })
        else { throw AstronomicalError.invalidSequence }
    }

    private static func validateMoon(_ events: [AstronomicalEvent],year: Int) throws {
        try validateChronological(events)
        let ticks=try events.map { try minuteInYear($0.timestamp) }
        let end=(CivilDate.isLeapYear(year) ? 366:365)*1440
        guard let first=ticks.first,let last=ticks.last,first < 10*1440,last >= end-10*1440
        else { throw AstronomicalError.invalidSequence }
        for i in 1..<events.count {
            guard case let .lunarPhase(a)=events[i-1].kind,case let .lunarPhase(b)=events[i].kind,
                  a.following == b,(4*1440...10*1440).contains(ticks[i]-ticks[i-1])
            else { throw AstronomicalError.invalidSequence }
        }
    }
}
