/// IAU standardized 88 three-letter constellation identifiers, not a sector
/// system and not a boundary-classification engine.
public enum IAUConstellation: String, CaseIterable, Hashable, Sendable {
    case andromeda = "And", antlia = "Ant", apus = "Aps", aquarius = "Aqr", aquila = "Aql"
    case ara = "Ara", aries = "Ari", auriga = "Aur", bootes = "Boo", caelum = "Cae"
    case camelopardalis = "Cam", cancer = "Cnc", canesVenatici = "CVn", canisMajor = "CMa", canisMinor = "CMi"
    case capricornus = "Cap", carina = "Car", cassiopeia = "Cas", centaurus = "Cen", cepheus = "Cep"
    case cetus = "Cet", chamaeleon = "Cha", circinus = "Cir", columba = "Col", comaBerenices = "Com"
    case coronaAustralis = "CrA", coronaBorealis = "CrB", corvus = "Crv", crater = "Crt", crux = "Cru"
    case cygnus = "Cyg", delphinus = "Del", dorado = "Dor", draco = "Dra", equuleus = "Equ"
    case eridanus = "Eri", fornax = "For", gemini = "Gem", grus = "Gru", hercules = "Her"
    case horologium = "Hor", hydra = "Hya", hydrus = "Hyi", indus = "Ind", lacerta = "Lac"
    case leo = "Leo", leoMinor = "LMi", lepus = "Lep", libra = "Lib", lupus = "Lup"
    case lynx = "Lyn", lyra = "Lyr", mensa = "Men", microscopium = "Mic", monoceros = "Mon"
    case musca = "Mus", norma = "Nor", octans = "Oct", ophiuchus = "Oph", orion = "Ori"
    case pavo = "Pav", pegasus = "Peg", perseus = "Per", phoenix = "Phe", pictor = "Pic"
    case pisces = "Psc", piscisAustrinus = "PsA", puppis = "Pup", pyxis = "Pyx", reticulum = "Ret"
    case sagitta = "Sge", sagittarius = "Sgr", scorpius = "Sco", sculptor = "Scl", scutum = "Sct"
    case serpens = "Ser", sextans = "Sex", taurus = "Tau", telescopium = "Tel", triangulum = "Tri"
    case triangulumAustrale = "TrA", tucana = "Tuc", ursaMajor = "UMa", ursaMinor = "UMi", vela = "Vel"
    case virgo = "Vir", volans = "Vol", vulpecula = "Vul"

    /// Familiar 13 ecliptic constellations; no claim about entry dates,
    /// epoch-dependent geometry or equal angular widths.
    public static let conventionalSolarPath: Set<Self> = [
        .aries,.taurus,.gemini,.cancer,.leo,.virgo,.libra,.scorpius,.ophiuchus,
        .sagittarius,.capricornus,.aquarius,.pisces
    ]
}

/// Equal-angle zodiac sectors and IAU constellations are distinct types.
public enum ZodiacSector: Int, CaseIterable, Hashable, Sendable {
    case aries = 0, taurus, gemini, cancer, leo, virgo, libra, scorpio, sagittarius, capricorn, aquarius, pisces
}

/// Choice of coordinate plane/model is separate from zero-point convention.
/// Provider support for a combination is not claimed in R0.
public enum SiderealProjectionMethod: String, Hashable, Sendable {
    case providerDefined, referenceEpochEcliptic, eclipticOfDate, solarSystemPlane
}

public enum ZodiacReference: Hashable, Sendable {
    case tropicalEclipticOfDate
    case sidereal(SiderealConvention,method: SiderealProjectionMethod)
}

public enum CelestialProjection: Hashable, Sendable {
    case iauConstellations
    case zodiac(ZodiacReference)
}

/// Auto is a deterministic application-purpose policy, never locale inference.
public enum CelestialPurpose: Hashable, Sendable {
    case generalAstronomy, tropicalZodiac, westernSidereal, indianSidereal
}

public enum CelestialProjectionSelection: Hashable, Sendable {
    case automatic(CelestialPurpose)
    case explicit(CelestialProjection)

    public static let defaultSelection = Self.automatic(.generalAstronomy)

    public var resolved: CelestialProjection {
        switch self {
        case let .explicit(value): value
        case .automatic(.generalAstronomy): .iauConstellations
        case .automatic(.tropicalZodiac): .zodiac(.tropicalEclipticOfDate)
        case .automatic(.westernSidereal): .zodiac(.sidereal(.faganBradley,method:.providerDefined))
        case .automatic(.indianSidereal): .zodiac(.sidereal(.lahiri,method:.providerDefined))
        }
    }
}

/// Supplied longitude in an already-resolved zodiac coordinate reference.
/// Exact microarcsecond coordinate representation does not imply measurement
/// precision. No computation of an ayanamsha, coordinate transform or orbit.
public struct ZodiacLongitude: Hashable, Sendable {
    public static let sectorWidth: Int64 = 108_000_000_000
    public static let fullCircle: Int64 = 1_296_000_000_000
    public let coordinate: Int64
    public let uncertainty: Int64?
    public let reference: ZodiacReference

    public init(microarcseconds: Int64,uncertaintyMicroarcseconds: Int64? = nil,
                reference: ZodiacReference) throws {
        guard (0..<Self.fullCircle).contains(microarcseconds) else { throw AstronomicalError.invalidLongitude }
        if let uncertaintyMicroarcseconds {
            guard (0...Self.fullCircle/2).contains(uncertaintyMicroarcseconds) else { throw AstronomicalError.invalidUncertainty }
        }
        self.coordinate = microarcseconds; self.uncertainty = uncertaintyMicroarcseconds; self.reference = reference
    }

    /// The half-open sector containing the nominal supplied coordinate.
    public func nominalSector(in requested: ZodiacReference) throws -> ZodiacSector {
        guard reference == requested else { throw AstronomicalError.referenceMismatch }
        guard let sector=ZodiacSector(rawValue:Int(coordinate/Self.sectorWidth))
        else { throw AstronomicalError.invalidLongitude }
        return sector
    }

    /// Requires a supplied symmetric bound; refusal at a possible transition
    /// (including wrap at 0/360) rather than silently guessing a sign.
    public func certainSector(in requested: ZodiacReference) throws -> ZodiacSector {
        let sector=try nominalSector(in:requested)
        guard let uncertainty else { throw AstronomicalError.ambiguousSector }
        let offset=coordinate%Self.sectorWidth
        guard uncertainty <= offset, uncertainty < Self.sectorWidth-offset else { throw AstronomicalError.ambiguousSector }
        return sector
    }
}
