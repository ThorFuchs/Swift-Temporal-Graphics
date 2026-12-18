/// Standard Unicode scalar identities and registered presentation sequences.
/// Selection is semantic; this type does not promise font coverage, outlines,
/// localized naming, or a particular platform appearance.
public struct CelestialUnicodeSymbol: Hashable, Sendable {
    public enum Presentation: Hashable, Sendable {
        case plainText
        case textAndEmoji
        case pictograph
    }

    public let scalar: Unicode.Scalar
    public let presentation: Presentation

    init(_ scalar: Unicode.Scalar, _ presentation: Presentation) {
        self.scalar = scalar
        self.presentation = presentation
    }

    public var unqualified: String { String(scalar) }

    /// nil when a standardized text presentation sequence is not registered.
    /// A returned string still requires a qualified outline font.
    public var text: String? {
        switch presentation {
        case .plainText: unqualified
        case .textAndEmoji: unqualified + "\u{FE0E}"
        case .pictograph: nil
        }
    }

    /// A bare pictograph when no registered variation sequence exists.
    public var emoji: String? {
        switch presentation {
        case .plainText: nil
        case .textAndEmoji: unqualified + "\u{FE0F}"
        case .pictograph: unqualified
        }
    }
}

/// Eight conventional phase pictographs, not an observational classification
/// or ephemeris algorithm. Quarter orientation is a conventional diagram,
/// not an apparent local lunar orientation.
public enum LunarPhaseSymbol: Int, CaseIterable, Hashable, Sendable {
    case newMoon = 0, waxingCrescent, firstQuarter, waxingGibbous
    case fullMoon, waningGibbous, lastQuarter, waningCrescent

    public init(principal: PrincipalLunarPhase) {
        switch principal {
        case .newMoon: self = .newMoon
        case .firstQuarter: self = .firstQuarter
        case .fullMoon: self = .fullMoon
        case .lastQuarter: self = .lastQuarter
        }
    }

    public var principal: PrincipalLunarPhase? {
        switch self {
        case .newMoon: .newMoon
        case .firstQuarter: .firstQuarter
        case .fullMoon: .fullMoon
        case .lastQuarter: .lastQuarter
        default: nil
        }
    }

    public var pictograph: CelestialUnicodeSymbol {
        switch self {
        case .newMoon: .init("\u{1F311}", .pictograph)
        case .waxingCrescent: .init("\u{1F312}", .pictograph)
        case .firstQuarter: .init("\u{1F313}", .pictograph)
        case .waxingGibbous: .init("\u{1F314}", .pictograph)
        case .fullMoon: .init("\u{1F315}", .textAndEmoji)
        case .waningGibbous: .init("\u{1F316}", .pictograph)
        case .lastQuarter: .init("\u{1F317}", .pictograph)
        case .waningCrescent: .init("\u{1F318}", .pictograph)
        }
    }

    /// Established geometrical alternatives for the four principal events.
    /// A nil result deliberately avoids inventing a substitute character.
    public var geometricTextSymbol: CelestialUnicodeSymbol? {
        switch self {
        case .newMoon: .init("\u{25CF}", .plainText)
        case .firstQuarter: .init("\u{25D0}", .plainText)
        case .fullMoon: .init("\u{25CB}", .plainText)
        case .lastQuarter: .init("\u{25D1}", .plainText)
        default: nil
        }
    }
}

public extension ZodiacSector {
    var unicodeSymbol: CelestialUnicodeSymbol {
        switch self {
        case .aries: .init("\u{2648}", .textAndEmoji)
        case .taurus: .init("\u{2649}", .textAndEmoji)
        case .gemini: .init("\u{264A}", .textAndEmoji)
        case .cancer: .init("\u{264B}", .textAndEmoji)
        case .leo: .init("\u{264C}", .textAndEmoji)
        case .virgo: .init("\u{264D}", .textAndEmoji)
        case .libra: .init("\u{264E}", .textAndEmoji)
        case .scorpio: .init("\u{264F}", .textAndEmoji)
        case .sagittarius: .init("\u{2650}", .textAndEmoji)
        case .capricorn: .init("\u{2651}", .textAndEmoji)
        case .aquarius: .init("\u{2652}", .textAndEmoji)
        case .pisces: .init("\u{2653}", .textAndEmoji)
        }
    }
}

public extension IAUConstellation {
    /// Conventional associated zodiac sign symbol (including Ophiuchus),
    /// not an official IAU glyph or assertion of a zodiac sector.
    /// Use rawValue (the IAU abbreviation) for all 88 official identities.
    var associatedZodiacSymbol: CelestialUnicodeSymbol? {
        switch self {
        case .aries: ZodiacSector.aries.unicodeSymbol
        case .taurus: ZodiacSector.taurus.unicodeSymbol
        case .gemini: ZodiacSector.gemini.unicodeSymbol
        case .cancer: ZodiacSector.cancer.unicodeSymbol
        case .leo: ZodiacSector.leo.unicodeSymbol
        case .virgo: ZodiacSector.virgo.unicodeSymbol
        case .libra: ZodiacSector.libra.unicodeSymbol
        case .scorpius: ZodiacSector.scorpio.unicodeSymbol
        case .sagittarius: ZodiacSector.sagittarius.unicodeSymbol
        case .capricornus: ZodiacSector.capricorn.unicodeSymbol
        case .aquarius: ZodiacSector.aquarius.unicodeSymbol
        case .pisces: ZodiacSector.pisces.unicodeSymbol
        case .ophiuchus: .init("\u{26CE}", .textAndEmoji)
        default: nil
        }
    }
}
