import Foundation
import TemporalCore
import TemporalAstronomy
import TemporalFoundation
import TemporalGraphics

public enum AstroDatePresentation: Hashable, Sendable {
    case sourceReported
    case local(zoneIdentifier: String)

    var calendarPolicy: AstronomicalDayPolicy {
        switch self {
        case .sourceReported: .sourceReportedDate
        case let .local(zone): .approximateUTAsUTC(zoneIdentifier:zone)
        }
    }
    var solarPolicy: AstronomicalDayPolicy {
        switch self {
        case .sourceReported: .sourceReportedDate
        case let .local(zone): .utcReportedMinute(zoneIdentifier:zone)
        }
    }
}

/// Domain-to-presentation adapter, optional product. All civil dates are
/// supplied by the two catalogs' admitted policies; no longitude computation.
public struct AstroCalendarPresentation: Sendable {
    public let calendar: CalendarEventCatalog
    public let solar: SolarIngressCatalog
    public let presentation: GregorianPresentation
    public let datePolicy: AstroDatePresentation
    public init(calendar: CalendarEventCatalog,solar: SolarIngressCatalog,
                presentation: GregorianPresentation,datePolicy: AstroDatePresentation) {
        self.calendar=calendar;self.solar=solar;self.presentation=presentation;self.datePolicy=datePolicy
    }

    private var lang: Int {
        switch presentation.locale { case .deDE: 1; case .frFR: 2; default: 0 }
    }
    private func tr(_ en: String,_ de: String,_ fr: String) -> String { [en,de,fr][lang] }
    private var headings: [AstroVisualTrack:String] {
        [.lunar:tr("Moon phases","Mondphasen","Phases lunaires"),
         .orbit:tr("Earth orbit","Erdbahn","Orbite terrestre"),
         .iau:tr("IAU constellations","IAU-Sternbilder","Constellations UAI"),
         .tropical:tr("Tropical","Tropisch","Tropical"),
         .faganBradley:"Fagan/Bradley",.lahiri:"Lahiri"]
    }
    private func sector(_ sector: ZodiacSector) -> String {
        let names = [
            ["Aries","Taurus","Gemini","Cancer","Leo","Virgo","Libra","Scorpio","Sagittarius","Capricorn","Aquarius","Pisces"],
            ["Widder","Stier","Zwillinge","Krebs","Löwe","Jungfrau","Waage","Skorpion","Schütze","Steinbock","Wassermann","Fische"],
            ["Bélier","Taureau","Gémeaux","Cancer","Lion","Vierge","Balance","Scorpion","Sagittaire","Capricorne","Verseau","Poissons"]
        ]
        return names[lang][sector.rawValue]
    }
    private func phase(_ phase: PrincipalLunarPhase) -> String {
        let names = [
            ["New moon","First quarter","Full moon","Last quarter"],
            ["Neumond","Erstes Viertel","Vollmond","Letztes Viertel"],
            ["Nouvelle lune","Premier quartier","Pleine lune","Dernier quartier"]
        ]
        return names[lang][phase.rawValue]
    }
    private func orbit(_ kind: EarthOrbitEvent) -> (String,String) {
        switch kind {
        case .perihelion: let s=tr("Perihelion","Perihel","Périhélie"); return (s,s)
        case .aphelion: let s=tr("Aphelion","Aphel","Aphélie"); return (s,s)
        case .marchEquinox: return (tr("March equinox","März-Äquinoktium","Équinoxe de mars"),tr("Equinox","Äquinoktium","Équinoxe"))
        case .septemberEquinox: return (tr("September equinox","September-Äquinoktium","Équinoxe de septembre"),tr("Equinox","Äquinoktium","Équinoxe"))
        case .juneSolstice: return (tr("June solstice","Juni-Sonnenwende","Solstice de juin"),tr("Solstice","Sonnenwende","Solstice"))
        case .decemberSolstice: return (tr("December solstice","Dezember-Sonnenwende","Solstice de décembre"),tr("Solstice","Sonnenwende","Solstice"))
        }
    }
    private func sourceTime(_ timestamp: AstronomicalTimestamp,solar: Bool) -> String {
        let h=timestamp.time.hour,m=timestamp.time.minute ?? 0
        let dateText: String
        if case let .day(_,mm,dd)=timestamp.date.granule {
            dateText=String(format:"%02d-%02d",mm,dd)
        } else { dateText="" }
        return dateText+" "+String(format:"%02d:%02d",h,m)+(solar ? tr(" model UTC"," Modell-UTC"," UTC modélisé") : " UT/GMT")
    }
    private func track(for projection: CelestialProjection) throws -> AstroVisualTrack {
        switch projection {
        case .iauConstellations: .iau
        case .zodiac(.tropicalEclipticOfDate): .tropical
        case .zodiac(.sidereal(.faganBradley,method:.providerDefined)): .faganBradley
        case .zodiac(.sidereal(.lahiri,method:.providerDefined)): .lahiri
        default: throw SolarCatalogError.unsupportedProjection
        }
    }

    private func model(year: Int,month: Int?,projections: [CelestialProjection]) throws -> AstroVisualModel {
        let date=try CivilDate(calendarSystem:.gregorianISO,granule:month.map{.month(year:year,month:$0)} ?? .year(year))
        let title: String
        if month != nil { title=tr("Astronomy","Astronomie","Astronomie")+" · "+(try presentation.bridge.monthTitle(date)) }
        else { title=tr("Astronomical calendar","Astronomischer Kalender","Calendrier astronomique")+" "+String(year) }
        let subtitle: String
        switch datePolicy {
        case .sourceReported: subtitle=tr("Source dates · geocentric solar transitions","Quelldaten · geozentrische Sonnenübergänge","Dates source · transitions solaires géocentriques")
        case let .local(zone): subtitle=zone+" · "+tr("Nominal local dates","Nominelle lokale Daten","Dates locales nominales")
        }
        let footer=tr("Nominal dates · UT/GMT and model UTC source labels · Sun entries",
                      "Nominelle Daten · UT/GMT und Modell-UTC · Sonneneintritte",
                      "Dates nominales · UT/GMT et UTC modélisé · Entrées du Soleil")
        var marks:[AstroVisualMark]=[]
        for entry in try calendar.projectedEvents(in:date,policy:datePolicy.calendarPolicy) {
            switch entry.event.kind {
            case let .lunarPhase(p):
                let label=phase(p)
                marks.append(.init(track:.lunar,day:entry.day.date,label:label,shortLabel:label,
                                   sourceTime:sourceTime(entry.event.timestamp,solar:false),
                                   symbol:LunarPhaseSymbol(principal:p).geometricTextSymbol?.unqualified))
            case let .earthOrbit(k):
                let (label,short)=orbit(k)
                marks.append(.init(track:.orbit,day:entry.day.date,label:label,shortLabel:short,
                                   sourceTime:sourceTime(entry.event.timestamp,solar:false),symbol:nil))
            }
        }
        let tracks:[AstroVisualTrack]=[.lunar,.orbit]+(try projections.map{try track(for:$0)})
        for projection in projections {
            let t=try track(for:projection)
            for entry in try solar.projectedTransitions(in:date,projection:projection,policy:datePolicy.solarPolicy) {
                let name: String,short: String,symbol: String?
                switch entry.ingress.destination {
                case let .constellation(c):
                    // Canonical IAU abbreviation, intentionally not a zodiac glyph.
                    name=tr("Sun enters","Sonne tritt ein:","Entrée du Soleil :")+" "+c.rawValue
                    short=c.rawValue;symbol=nil
                case let .zodiac(s):
                    short=sector(s); name=tr("Sun enters","Sonne tritt ein:","Entrée du Soleil :")+" "+short
                    // Explicit pinned monochrome face uses the base scalar;
                    // variation identifiers remain available in the semantic API.
                    symbol=s.unicodeSymbol.unqualified
                }
                marks.append(.init(track:t,day:entry.day.date,label:name,shortLabel:short,
                                   sourceTime:sourceTime(entry.ingress.timestamp,solar:true),symbol:symbol))
            }
        }
        // Group by civil date and track, not by mixed time-scale instant.
        marks.sort { a,b in
            func coord(_ mark: AstroVisualMark)->[Int] {
                if case let .day(y,m,d)=mark.day.granule { return [y,m,d,mark.track.rawValue] }
                return []
            }
            if coord(a) != coord(b) { return coord(a).lexicographicallyPrecedes(coord(b)) }
            return a.sourceTime<b.sourceTime
        }
        return AstroVisualModel(year:year,month:month,title:title,subtitle:subtitle,footer:footer,
                                tracks:tracks,headings:headings,marks:marks)
    }
    public func annual(year: Int) throws -> AstroVisualModel {
        try model(year:year,month:nil,projections:SolarIngressCatalog.availableProjections)
    }
    public func agenda(year: Int,month: Int,selection: CelestialProjectionSelection) throws -> AstroVisualModel {
        try model(year:year,month:month,projections:[selection.resolved])
    }
}
