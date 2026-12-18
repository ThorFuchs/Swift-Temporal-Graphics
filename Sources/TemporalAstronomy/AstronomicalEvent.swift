import TemporalCore

public enum AstronomicalError: Error, Equatable, Sendable {
    case expectedDay, expectedMinute, unsupportedScale, invalidZone
    case invalidProvenance, invalidDigest, digestMismatch, unsupportedSourceVersion
    case invalidAnnualYear, invalidResponse, invalidSequence, invalidPhenomenon
    case invalidLongitude, invalidUncertainty, ambiguousSector, referenceMismatch
}

/// A provider's stated scale; unspecified UT is intentionally NOT UTC or UT1.
public enum AstronomicalTimeScale: String, Hashable, Sendable {
    case universalTimeUnspecified, utc, ut1, tai, tt, tdb
}

/// The reported civil-coordinate label at minute precision, not an exact
/// TemporalInstant, leap-second conversion or a guaranteed uncertainty interval.
public struct AstronomicalTimestamp: Hashable, Sendable {
    public let date: CivilDate
    public let time: CivilTime
    public let scale: AstronomicalTimeScale

    public init(date: CivilDate,time: CivilTime,scale: AstronomicalTimeScale) throws {
        guard date.granule.kind == .day else { throw AstronomicalError.expectedDay }
        guard time.precision == .minute else { throw AstronomicalError.expectedMinute }
        self.date = date; self.time = time; self.scale = scale
    }
}

public enum PrincipalLunarPhase: Int, CaseIterable, Hashable, Sendable {
    case newMoon = 0, firstQuarter = 1, fullMoon = 2, lastQuarter = 3

    public var following: Self {
        // Four closed cases by definition; no ephemeris calculation.
        switch self {
        case .newMoon: .firstQuarter
        case .firstQuarter: .fullMoon
        case .fullMoon: .lastQuarter
        case .lastQuarter: .newMoon
        }
    }
}

/// Month names avoid northern/southern hemisphere season ambiguity.
public enum EarthOrbitEvent: String, CaseIterable, Hashable, Sendable {
    case perihelion, marchEquinox, juneSolstice, aphelion, septemberEquinox, decemberSolstice
}

public enum AstronomicalEventKind: Hashable, Sendable {
    case lunarPhase(PrincipalLunarPhase)
    case earthOrbit(EarthOrbitEvent)
}

/// Geocentric principal lunar phases and Earth-orbit events are global events,
/// not local visibility, predictions of observed crescent, or interpreted signs.
public struct AstronomicalEvent: Hashable, Sendable {
    public let kind: AstronomicalEventKind
    public let timestamp: AstronomicalTimestamp
    public init(kind: AstronomicalEventKind,timestamp: AstronomicalTimestamp) {
        self.kind = kind; self.timestamp = timestamp
    }
}
