import Foundation
import TemporalCore

public enum CalendarPresetError: Error, Equatable, Sendable {
    case invalidSnapshot, unknownPreset, outsideCoverage, expectedCivilDay, ruleProjectionNotAdmitted
}

/// Categories are distinct. A national day, bank holiday and public holiday
/// are not interchangeable. R1 additionally admits the bounded regular federal schedule.
public enum CalendarObservanceKind: String, Decodable, Hashable, Sendable {
    case publicHoliday, bankHoliday, federalHoliday, nationalCommemoration, schoolHoliday, nameDay
}
public enum CalendarPresetCoverage: String, Decodable, Hashable, Sendable {
    case nationalOnly, statewideOnly, bankHolidayDivision, federalRegularSchedule
}
public enum CalendarPresetBasis: String, Decodable, Hashable, Sendable {
    case legacyPilot, publishedSchedule, ruleProjection
}
public enum CalendarPresetAdmission: Sendable {
    case publishedOnly, includeRuleProjections
}
public enum CalendarObservanceOccurrence: String, Decodable, Hashable, Sendable {
    case onDate, substitute
}
public struct CalendarPresetSource: Decodable, Hashable, Sendable {
    public let url, rightsURL, attribution, license: String
}
public struct CalendarObservance: Hashable, Sendable {
    public let id: String
    public let day: CivilDate
    public let label: String
    public let nominalDay: CivilDate?
    public let occurrence: CalendarObservanceOccurrence
}
public struct CalendarPreset: Sendable {
    public let id, country, label, language: String
    public let subdivisions: [String]
    public let coverage: CalendarPresetCoverage
    public let kind: CalendarObservanceKind
    public let source: CalendarPresetSource
    public let year: Int
    public let basis: CalendarPresetBasis
    public let events: [CalendarObservance]

    /// Coverage is fail-closed. An unknown year never looks like a year
    /// without holidays. These are local civil dates, not UTC instants.
    public func events(in range: CivilDateRange) throws -> [CalendarObservance] {
        guard case let .day(a, _, _) = range.first.granule,
              case let .day(b, _, _) = range.last.granule
        else { throw CalendarPresetError.expectedCivilDay }
        guard a == year, b == year else { throw CalendarPresetError.outsideCoverage }
        return try events.filter { try range.contains($0.day) }
    }
    /// Geometry-independent, lossless annotation payload.
    public func annotations(in range: CivilDateRange) throws -> [CivilDate: [CalendarObservance]] {
        Dictionary(grouping: try events(in: range), by: \.day)
    }
}

public struct CalendarPresetCatalog: Sendable {
    public let revision, asOf: String
    public let year: Int
    public let presets: [CalendarPreset]

    private struct Wire: Decodable {
        let schemaVersion, year: Int
        let revision, asOf: String
        let presets: [Pack]
        struct Pack: Decodable {
            let id, country, label, language: String
            let subdivisions: [String]
            let coverage: CalendarPresetCoverage
            let kind: CalendarObservanceKind
            let source: CalendarPresetSource
            let basis: CalendarPresetBasis?
            let events: [Event]
        }
        struct Event: Decodable {
            let id, day, label: String
            let nominalDay: String?
            let occurrence: CalendarObservanceOccurrence
        }
    }

    private static func civilDay(_ value: String) throws -> CivilDate {
        let parts = value.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              parts.allSatisfy({ $0.utf8.allSatisfy { (48...57).contains($0) } }),
              let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2])
        else { throw CalendarPresetError.invalidSnapshot }
        return try CivilDate(calendarSystem: .gregorianISO, granule: .day(year: y, month: m, day: d))
    }

    /// R0 deliberately exposes only the bundled, version-controlled pilot.
    /// No implicit network, clock, region or language selection.
    public static func bundled() throws -> Self {
        guard let directory = Bundle.module.url(forResource: "Resources", withExtension: nil)
        else { throw CalendarPresetError.invalidSnapshot }
        return try decode(Data(contentsOf: directory.appendingPathComponent("observances-2027.json")))
    }
    static func decode(_ data: Data) throws -> Self {
        let wire = try JSONDecoder().decode(Wire.self, from: data)
        guard (1...2).contains(wire.schemaVersion), (1600...9999).contains(wire.year),
              !wire.revision.isEmpty, !wire.presets.isEmpty,
              Set(wire.presets.map(\.id)).count == wire.presets.count
        else { throw CalendarPresetError.invalidSnapshot }
        _ = try civilDay(wire.asOf)
        let packs = try wire.presets.map { pack -> CalendarPreset in
            guard !pack.id.isEmpty, !pack.label.isEmpty, !pack.language.isEmpty,
                  pack.country.utf8.count == 2, pack.country.utf8.allSatisfy({ (65...90).contains($0) }),
                  Set(pack.subdivisions).count == pack.subdivisions.count,
                  pack.subdivisions.allSatisfy({ $0.hasPrefix(pack.country + "-") }),
                  (pack.coverage == .nationalOnly || pack.coverage == .federalRegularSchedule) == pack.subdivisions.isEmpty,
                  (pack.coverage == .bankHolidayDivision) == (pack.kind == .bankHoliday),
                  (pack.coverage == .federalRegularSchedule) == (pack.kind == .federalHoliday),
                  pack.kind == .publicHoliday || pack.kind == .bankHoliday || pack.kind == .federalHoliday,
                  wire.schemaVersion == 1 ? pack.basis == nil : (pack.basis != nil && pack.basis != .legacyPilot),
                  !pack.source.attribution.isEmpty, !pack.source.license.isEmpty,
                  pack.source.url.hasPrefix("https://"), pack.source.rightsURL.hasPrefix("https://"),
                  !pack.events.isEmpty, Set(pack.events.map(\.id)).count == pack.events.count
            else { throw CalendarPresetError.invalidSnapshot }
            let events = try pack.events.map { event -> CalendarObservance in
                let day = try civilDay(event.day)
                let nominal = try event.nominalDay.map { try civilDay($0) }
                guard case let .day(y, _, _) = day.granule, y == wire.year,
                      !event.id.isEmpty, !event.label.isEmpty,
                      (event.occurrence == .substitute) == (nominal != nil),
                      nominal != day
                else { throw CalendarPresetError.invalidSnapshot }
                return CalendarObservance(id: event.id, day: day, label: event.label,
                    nominalDay: nominal, occurrence: event.occurrence)
            }
            // Source date order is part of the frozen snapshot contract.
            for i in events.indices.dropFirst() {
                let previous = events[i-1], current = events[i]
                guard try previous.day.precedes(current.day)
                    || (previous.day == current.day && previous.id < current.id)
                else { throw CalendarPresetError.invalidSnapshot }
            }
            return CalendarPreset(id: pack.id, country: pack.country, label: pack.label,
                language: pack.language, subdivisions: pack.subdivisions, coverage: pack.coverage,
                kind: pack.kind, source: pack.source, year: wire.year, basis: pack.basis ?? .legacyPilot, events: events)
        }
        return Self(revision: wire.revision, asOf: wire.asOf, year: wire.year, presets: packs)
    }

    public func preset(_ id: String) throws -> CalendarPreset {
        guard let value = presets.first(where: { $0.id == id })
        else { throw CalendarPresetError.unknownPreset }
        return value
    }
}
