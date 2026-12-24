import Foundation
import TemporalCore

public enum SolarCatalogError: Error, Equatable, Sendable {
    case unsupportedProjection, unsupportedYear, invalidCatalog, unsupportedGranule, missingResource
}

/// A solar destination on a chosen celestial projection, never a horoscope.
public enum SolarDestination: Hashable, Sendable {
    case constellation(IAUConstellation)
    case zodiac(ZodiacSector)
}

/// Nominal geocentric solar crossing, rounded to the modelled UTC minute.
/// A future clock label assumes the producer's frozen leap-second table.
/// Neither a physical exact instant nor a guarantee of a true civil event day.
public struct SolarIngress: Hashable, Sendable {
    public let destination: SolarDestination
    public let projection: CelestialProjection
    public let timestamp: AstronomicalTimestamp
}

public struct ProjectedSolarIngress: Hashable, Sendable {
    public let ingress: SolarIngress
    public let day: AstronomicalDayProjection
}

public struct SolarCatalogProvenance: Hashable, Sendable {
    public let generator, model, method, clockModel: String
    public let providerDocumentation: String
}

public struct SolarIngressCatalog: Sendable {
    public static let supportedYears = 2001...2050
    public static let version = "solar-2001-2050-r2"
    public static let sha256 = "26ae4b9ab7a4df79671ada9df4fdf123f9d277b4bd11490deb752e780275fab1"
    public static let availableProjections: [CelestialProjection] = [
        .iauConstellations,.zodiac(.tropicalEclipticOfDate),
        .zodiac(.sidereal(.faganBradley,method:.providerDefined)),
        .zodiac(.sidereal(.lahiri,method:.providerDefined))
    ]
    /// Closed catalogue admission; other registry members retain their identity
    /// but are not silently substituted with one of these four series.
    public static func isAvailable(_ projection: CelestialProjection) -> Bool {
        availableProjections.contains(projection)
    }

    private static let order: [IAUConstellation] = [
        .aries,.taurus,.gemini,.cancer,.leo,.virgo,.libra,.scorpius,.ophiuchus,
        .sagittarius,.capricornus,.aquarius,.pisces
    ]
    private static let keys = ["iau","tropical","sidereal-fagan-bradley","sidereal-lahiri"]
    private static let clock = "Nominal model UTC, frozen leap-second history; nearest minute"
    private let series: [CelestialProjection:[SolarIngress]]

    private struct Rows: Decodable {
        let schemaVersion,firstYear,lastYear: Int
        let version,timeLabel: String
        let iauOrder: [String]
        let series: [String:[[Int]]]
    }

    public static func bundled(sha256: any SnapshotSHA256) throws -> Self {
        guard let directory = Bundle.module.url(forResource:"SolarCatalog",withExtension:nil)
        else { throw SolarCatalogError.missingResource }
        return try decode(Data(contentsOf:directory.appendingPathComponent("solar.json")),sha256:sha256)
    }

    #if canImport(CryptoKit)
    @available(macOS 10.15, iOS 13, tvOS 13, watchOS 6, *)
    public static func bundled() throws -> Self {
        try bundled(sha256:AppleSnapshotSHA256())
    }
    #endif

    static func decode(_ data: Data,sha256: any SnapshotSHA256) throws -> Self {
        guard data.count <= 131_072,try sha256.digest(of:data) == Self.sha256
        else { throw AstronomicalError.digestMismatch }
        let rows = try JSONDecoder().decode(Rows.self,from:data)
        guard rows.schemaVersion == 1,rows.version == version,rows.timeLabel == "modelledUTCMinute",
              rows.firstYear == 2001,rows.lastYear == 2050, rows.iauOrder == order.map(\.rawValue),
              Set(rows.series.keys) == Set(keys) else { throw SolarCatalogError.invalidCatalog }
        var all: [CelestialProjection:[SolarIngress]] = [:]
        for (index,key) in keys.enumerated() {
            let projection = availableProjections[index]
            let n = index == 0 ? order.count : ZodiacSector.allCases.count
            guard let stream = rows.series[key],stream.count == 50*n+2 else { throw SolarCatalogError.invalidCatalog }
            var last: [Int]?,result: [SolarIngress] = [], annual: [Int:Int] = [:]
            for row in stream {
                guard row.count == 6,(0..<n).contains(row[5]),(2000...2051).contains(row[0]),
                      last.map({ Array($0.prefix(5)).lexicographicallyPrecedes(Array(row.prefix(5))) && ($0[5]+1)%n == row[5] }) ?? true
                else { throw SolarCatalogError.invalidCatalog }
                let destination: SolarDestination
                if index == 0 { destination = .constellation(order[row[5]]) }
                else {
                    guard let sector = ZodiacSector(rawValue:row[5]) else { throw SolarCatalogError.invalidCatalog }
                    destination = .zodiac(sector)
                }
                let date = try CivilDate(calendarSystem:.gregorianISO,granule:.day(year:row[0],month:row[1],day:row[2]))
                let timestamp = try AstronomicalTimestamp(date:date,time:CivilTime(hour:row[3],minute:row[4]),scale:.utc)
                result.append(SolarIngress(destination:destination,projection:projection,timestamp:timestamp))
                annual[row[0],default:0] += 1
                last = row
            }
            guard annual[2000] == 1,annual[2051] == 1,
                  supportedYears.allSatisfy({annual[$0] == n}) else { throw SolarCatalogError.invalidCatalog }
            all[projection] = result
        }
        return Self(series:all)
    }

    public func provenance(for projection: CelestialProjection) throws -> SolarCatalogProvenance {
        guard Self.isAvailable(projection) else { throw SolarCatalogError.unsupportedProjection }
        switch projection {
        case .iauConstellations:
            return .init(generator:"Astropy 7.2.0 / ERFA",model:"Geocentric apparent Sun; Roman 1987 IAU boundary table",
                         method:"B1875 precessed geocentric direction",clockModel:Self.clock,
                         providerDocumentation:"https://docs.astropy.org/en/stable/api/astropy.coordinates.get_constellation.html")
        case .zodiac(.tropicalEclipticOfDate):
            return .init(generator:"Astropy 7.2.0 / ERFA",model:"Geocentric apparent Sun",
                         method:"True ecliptic and equinox of date",clockModel:Self.clock,
                         providerDocumentation:"https://docs.astropy.org/en/stable/api/astropy.coordinates.get_sun.html")
        case let .zodiac(.sidereal(convention,method:_)):
            let zeroPoint = convention == .lahiri
                ? "true ayanamsha 23°15′00″ on 21 March 1956, 0h (Calendar Reform Committee)"
                : "mean ayanamsha 24°02′31.36″ at B1950.0 (Fagan/Allen)"
            return .init(generator:"Astropy 7.2.0 / ERFA",model:"Geocentric apparent Sun",
                         method:"True ecliptic of date minus "+zeroPoint+"; IAU 2006 precession, IAU 2000A nutation",
                         clockModel:Self.clock,
                         providerDocumentation:"https://docs.astropy.org/en/stable/api/astropy.coordinates.get_sun.html")
        }
    }

    public func transitions(inSourceYear year: Int,projection: CelestialProjection) throws -> [SolarIngress] {
        guard Self.supportedYears.contains(year) else { throw SolarCatalogError.unsupportedYear }
        guard let events = series[projection] else { throw SolarCatalogError.unsupportedProjection }
        return events.filter { if case let .day(y,_,_) = $0.timestamp.date.granule { return y == year }; return false }
    }

    /// The caller selects the date policy; UTC minute labels must not use the
    /// R1B unspecified-UT approximation. Boundary witnesses are included.
    public func projectedTransitions(in date: CivilDate,projection: CelestialProjection,
                                     policy: AstronomicalDayPolicy) throws -> [ProjectedSolarIngress] {
        let year: Int
        switch date.granule {
        case let .year(y),let .quarter(y,_),let .month(y,_),let .day(y,_,_): year=y
        default: throw SolarCatalogError.unsupportedGranule
        }
        guard Self.supportedYears.contains(year) else { throw SolarCatalogError.unsupportedYear }
        guard let events = series[projection] else { throw SolarCatalogError.unsupportedProjection }
        var result: [ProjectedSolarIngress] = []
        for event in events {
            guard case let .day(y0,_,_) = event.timestamp.date.granule,(year-1...year+1).contains(y0) else { continue }
            let day = try AstronomicalCalendarBridge.project(event.timestamp,policy:policy)
            guard case let .day(y,m,d) = day.date.granule,y == year else { continue }
            let matches: Bool
            switch date.granule {
            case .year: matches=true
            case let .quarter(_,q): matches=(m-1)/3+1==q
            case let .month(_,mm): matches=m==mm
            case let .day(_,mm,dd): matches=m==mm && d==dd
            default: matches=false
            }
            if matches { result.append(.init(ingress:event,day:day)) }
        }
        return result
    }
}
