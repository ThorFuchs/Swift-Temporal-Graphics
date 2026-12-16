import Foundation
import TemporalCore

/// Keep identity, provenance and admission basis with every returned event.
public struct ScopedCalendarObservance: Hashable, Sendable {
    public let presetID, revision, asOf: String
    public let basis: CalendarPresetBasis
    public let kind: CalendarObservanceKind
    public let source: CalendarPresetSource
    public let event: CalendarObservance
}

/// Frozen editions, never a clock- or locale-driven "latest" alias.
public enum CalendarPresetEdition: String, CaseIterable, Sendable {
    case r1 = "R1"
    case r2 = "R2"

    fileprivate var revision: String {
        switch self {
        case .r1: "observance-r1-2024-2028-v1"
        case .r2: "observance-r2-2024-2028-v1"
        }
    }

    fileprivate var presetIDs: [String] {
        let baseline = ["de-national","de-by-statewide","gb-england-wales","gb-scotland","gb-northern-ireland","fr-national","us-federal-regular"]
        switch self {
        case .r1: return baseline
        case .r2: return baseline + ["at-national","ch-federal-only","ch-zh-cantonwide","it-national","se-national","no-national","dk-national","fi-national"]
        }
    }
}

/// One explicit immutable edition. R0's single-year API remains unchanged.
public struct CalendarPresetSeries: Sendable {
    public let revision, asOf: String
    public let years: ClosedRange<Int>
    public let presetIDs: [String]
    private let catalogs: [Int: CalendarPresetCatalog]

    private struct Manifest: Decodable {
        let schemaVersion: Int
        let revision, asOf: String
        let years: [Int]
        let presetIDs: [String]
    }
    /// Compatibility entry point: remains R1 even when newer editions exist.
    public static func bundled() throws -> Self {
        try bundled(edition: .r1)
    }

    public static func bundled(edition: CalendarPresetEdition) throws -> Self {
        guard let directory = Bundle.module.url(forResource: "Resources", withExtension: nil)
        else { throw CalendarPresetError.invalidSnapshot }
        let root = directory.appendingPathComponent(edition.rawValue)
        let m = try JSONDecoder().decode(Manifest.self, from: Data(contentsOf: root.appendingPathComponent("manifest.json")))
        guard m.schemaVersion == 1, m.years == Array(2024...2028),
              m.revision == edition.revision,
              m.asOf == "2026-12-16",
              m.presetIDs == edition.presetIDs
        else { throw CalendarPresetError.invalidSnapshot }
        var values: [Int: CalendarPresetCatalog] = [:]
        for y in m.years {
            let c = try CalendarPresetCatalog.decode(Data(contentsOf: root.appendingPathComponent("observances-\(y).json")))
            guard c.year == y, c.revision == m.revision, c.asOf == m.asOf,
                  c.presets.map(\.id) == m.presetIDs,
                  c.presets.allSatisfy({ $0.basis != .legacyPilot })
            else { throw CalendarPresetError.invalidSnapshot }
            values[y] = c
        }
        // Scope must not drift between yearly snapshots.
        guard let first = values[2024] else { throw CalendarPresetError.invalidSnapshot }
        for c in values.values {
            for (p,q) in zip(first.presets,c.presets) {
                guard p.country == q.country, p.subdivisions == q.subdivisions, p.label == q.label,
                      p.coverage == q.coverage, p.kind == q.kind, p.language == q.language,
                      p.basis == q.basis, p.source == q.source
                else { throw CalendarPresetError.invalidSnapshot }
            }
        }
        return Self(revision:m.revision,asOf:m.asOf,years:2024...2028,presetIDs:m.presetIDs,catalogs:values)
    }
    public func preset(_ id: String, year: Int) throws -> CalendarPreset {
        guard let c = catalogs[year] else { throw CalendarPresetError.outsideCoverage }
        return try c.preset(id)
    }
    /// Range is indexed by observed civil day, not the nominal holiday year.
    /// No partial coverage: every requested year must exist and be admitted.
    public func events(presetID: String, in range: CivilDateRange,
                       admission: CalendarPresetAdmission = .publishedOnly) throws -> [ScopedCalendarObservance] {
        guard case let .day(a, _, _) = range.first.granule,
              case let .day(b, _, _) = range.last.granule
        else { throw CalendarPresetError.expectedCivilDay }
        guard years.contains(a), years.contains(b) else { throw CalendarPresetError.outsideCoverage }
        guard presetIDs.contains(presetID) else { throw CalendarPresetError.unknownPreset }
        var result: [ScopedCalendarObservance] = []
        for y in a...b {
            let p = try preset(presetID,year:y)
            if p.basis == .ruleProjection, case .publishedOnly = admission {
                throw CalendarPresetError.ruleProjectionNotAdmitted
            }
            for e in p.events where try range.contains(e.day) {
                result.append(.init(presetID:p.id,revision:revision,asOf:asOf,basis:p.basis,kind:p.kind,source:p.source,event:e))
            }
        }
        return result
    }
    public func annotations(presetID: String, in range: CivilDateRange,
                            admission: CalendarPresetAdmission = .publishedOnly) throws -> [CivilDate:[ScopedCalendarObservance]] {
        Dictionary(grouping:try events(presetID:presetID,in:range,admission:admission),by:{ $0.event.day })
    }
}
