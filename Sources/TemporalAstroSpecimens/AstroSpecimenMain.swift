import Foundation
import TemporalCore
import TemporalFoundation
import TemporalAstronomy
import TemporalDesign
import TemporalGraphics
import TemporalAstroGraphics
import TemporalSVG

private enum SpecimenError: Error { case arguments, platform, nonemptyOutput }
private struct Entry: Codable {
    let id,kind,theme,locale,policy: String
    let year,month,events,glyphs: Int
    let width,height: Double
}

@main
struct AstroSpecimenMain {
    static func main() throws {
        #if os(macOS)
        guard #available(macOS 10.15, *) else { throw SpecimenError.platform }
        guard CommandLine.arguments.count==2 else { throw SpecimenError.arguments }
        try run(directory:URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true))
        #else
        throw SpecimenError.platform
        #endif
    }

    #if os(macOS)
    @available(macOS 10.15, *)
    private static func run(directory: URL) throws {
        let fm=FileManager.default
        if fm.fileExists(atPath:directory.path), !(try fm.contentsOfDirectory(atPath:directory.path)).isEmpty {
            throw SpecimenError.nonemptyOutput
        }
        let out=directory.appendingPathComponent("SVG",isDirectory:true)
        try fm.createDirectory(at:out,withIntermediateDirectories:true)
        let calendar=try CalendarEventCatalog.bundled(),solar=try SolarIngressCatalog.bundled()
        let fonts=try PinnedCoreTextFonts.bundled(includeAstronomySymbols:true)
        // Explicitly test every admitted shape, independently of specimen incidence.
        let symbolStyle=TextStyle(fontFamily:AstroVisualTokens.symbolFontFamily,size:20,color:"#000000")
        for sector in ZodiacSector.allCases { _ = try fonts.measure(sector.unicodeSymbol.unqualified,style:symbolStyle) }
        for phase in PrincipalLunarPhase.allCases {
            if let s=LunarPhaseSymbol(principal:phase).geometricTextSymbol { _=try fonts.measure(s.unqualified,style:symbolStyle) }
        }
        let renderer=AstroTrackRenderer(tokens:try DesignTokens.atlas(),measurer:fonts)
        var entries:[Entry]=[]
        func emit(_ id: String,year: Int,month: Int?,purpose: CelestialPurpose = .generalAstronomy,
                  theme: ThemeName,locale: GregorianPresentationLocale,policy: AstroDatePresentation,
                  policyName: String) throws {
            let p=try GregorianPresentation(locale:locale)
            let adapter=AstroCalendarPresentation(calendar:calendar,solar:solar,presentation:p,datePolicy:policy)
            let model: AstroVisualModel,scene: TemporalScene
            if let month {
                model=try adapter.agenda(year:year,month:month,selection:.automatic(purpose))
                scene=try renderer.agenda(model,bridge:p.bridge,theme:theme)
            } else {
                model=try adapter.annual(year:year)
                scene=try renderer.annual(model,bridge:p.bridge,theme:theme)
            }
            try fonts.renderOutlined(scene).write(to:out.appendingPathComponent(id+".svg"),atomically:true,encoding:.utf8)
            entries.append(.init(id:id,kind:month==nil ? "annual":"agenda",theme:theme.rawValue,locale:locale.rawValue,
                                 policy:policyName,year:year,month:month ?? 0,events:model.marks.count,
                                 glyphs:model.marks.filter{$0.symbol != nil}.count,width:scene.size.width,height:scene.size.height))
        }
        for theme in ThemeName.allCases {
            try emit("annual-"+theme.rawValue,year:2026,month:nil,theme:theme,locale:.enGB,policy:.sourceReported,policyName:"source")
            try emit("agenda-iau-"+theme.rawValue,year:2026,month:11,theme:theme,locale:.enGB,
                     policy:.sourceReported,policyName:"source")
        }
        try emit("annual-de-midnight",year:2026,month:nil,theme:.midnight,locale:.deDE,
                 policy:.local(zoneIdentifier:"Europe/Berlin"),policyName:"Europe/Berlin")
        try emit("agenda-de-tropical",year:2026,month:6,purpose:.tropicalZodiac,theme:.editorial,locale:.deDE,
                 policy:.local(zoneIdentifier:"Europe/Berlin"),policyName:"Europe/Berlin")
        try emit("agenda-fr-lahiri",year:2026,month:1,purpose:.indianSidereal,theme:.botanical,locale:.frFR,
                 policy:.sourceReported,policyName:"source")
        try emit("agenda-us-fagan",year:2026,month:1,purpose:.westernSidereal,theme:.modernist,locale:.enUS,
                 policy:.local(zoneIdentifier:"America/Los_Angeles"),policyName:"America/Los_Angeles")
        let encoder=JSONEncoder();encoder.outputFormatting=[.prettyPrinted,.sortedKeys,.withoutEscapingSlashes]
        try encoder.encode(entries).write(to:directory.appendingPathComponent("manifest.json"),options:.atomic)
        print("ASTRO_SPECIMENS=\(entries.count)")
    }
    #endif
}
