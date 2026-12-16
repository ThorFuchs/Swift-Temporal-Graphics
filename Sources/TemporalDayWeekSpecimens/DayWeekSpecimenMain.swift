import Foundation
import TemporalCore
import TemporalFoundation
import TemporalDesign
import TemporalGraphics
import TemporalSVG

private enum SpecimenError: Error { case arguments, platform, nonemptyOutput }
private struct Entry: Codable {
    let id,profile,mode,theme,locale,orientation: String
    let dates: [String]
    let isoWeek: String?
    let firstWeekday: Int
    let width,height: Double
}
private struct Manifest: Codable { let revision: String; let entries: [Entry] }

@main
struct DayWeekSpecimenMain {
    static func main() throws {
        #if os(macOS)
        guard #available(macOS 10.15, *) else { throw SpecimenError.platform }
        guard CommandLine.arguments.count == 2 else { throw SpecimenError.arguments }
        try run(directory:URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true))
        #else
        throw SpecimenError.platform
        #endif
    }
    #if os(macOS)
    @available(macOS 10.15, *)
    private static func run(directory: URL) throws {
        let fm=FileManager.default
        if fm.fileExists(atPath:directory.path),
           !(try fm.contentsOfDirectory(atPath:directory.path)).isEmpty { throw SpecimenError.nonemptyOutput }
        let svg=directory.appendingPathComponent("SVG",isDirectory:true)
        try fm.createDirectory(at:svg,withIntermediateDirectories:true)
        let fonts=try PinnedCoreTextFonts.bundled()
        let renderer=DayWeekRenderer(tokens:try DesignTokens.atlas(),measurer:fonts)
        var entries:[Entry]=[]
        func date(_ g: DateGranule) throws -> CivilDate { try CivilDate(calendarSystem:.gregorianISO,granule:g) }
        func day(_ y: Int,_ m: Int,_ d: Int) throws -> CivilDate { try date(.day(year:y,month:m,day:d)) }
        func key(_ d: CivilDate) throws -> String {
            guard case let .day(y,m,n)=d.granule else { throw SpecimenError.arguments }
            return String(format:"%04d-%02d-%02d",y,m,n)
        }
        let baseDay=DayWeekContext.day(try day(2026,12,16))
        let baseWeek=DayWeekContext.isoWeek(try date(.week(weekYear:2026,week:51)))
        func emit(_ id: String,profile: DayWeekProfile,context: DayWeekContext,mode: String,theme: ThemeName,
                  locale: GregorianPresentationLocale = .enUS,first: Weekday? = nil,
                  orientation: WeekStripOrientation = .horizontal) throws {
            let presentation=try GregorianPresentation(locale:locale,firstWeekday:first)
            let p=try DayWeekProjection(context:context,presentation:presentation,mutedWeekdays:[.saturday,.sunday])
            let days=p.days.map(\.date),isDay=days.count==1
            let content: DayWeekMode
            switch mode {
            case "highlight":
                if isDay { content = .highlight(days:[days[0]],ranges:[]) }
                else {
                    content = .highlight(days:[days[3]],ranges:[
                        try CivilDateRange(first:presentation.bridge.day(after:days[0],offset:-1),last:days[1]),
                        try CivilDateRange(first:days[5],last:presentation.bridge.day(after:days[6]))
                    ])
                }
            case "annotation":
                content = .annotation(isDay ? [days[0]:[.accent,.warm,.secondary]] :
                    [days[0]:[.accent],days[3]:[.accent,.warm,.secondary],days[6]:[.warm,.secondary]])
            case "content":
                if isDay {
                    content = .content([days[0]:locale == .deDE ? ["Frühlingsnotiz","Ein ruhiger Tag","Kalenderblatt"] :
                        ["Winter exhibition","Opening of the collection","Gallery notes"]])
                } else {
                    content = .content(locale == .frFR ? [days[0]:["Musée","Exposition"],days[3]:["Réunion","À confirmer"],days[6]:["Lecture"]] :
                        [days[0]:["Museum","Notes"],days[3]:["Exhibition","Opening"],days[6]:["Walk"]])
                }
            default: content = .structure
            }
            let size: Size
            switch profile {
            case .dayCard: size=Size(width:480,height:440)
            case .dayFolio: size=Size(width:960,height:420)
            case .weekStrip: size=orientation == .vertical ? Size(width:650,height:1350) : Size(width:1100,height:420)
            case .weekGrid: size=Size(width:1240,height:470)
            }
            let scene=try renderer.scene(projection:p,profile:profile,mode:content,theme:theme,size:size,orientation:orientation)
            try fonts.renderOutlined(scene).write(to:svg.appendingPathComponent(id+".svg"),atomically:true,encoding:.utf8)
            entries.append(Entry(id:id,profile:profile.rawValue,mode:mode,theme:theme.rawValue,locale:locale.rawValue,
                                 orientation:orientation.rawValue,dates:try days.map(key),isoWeek:p.isoWeekLabel,
                                 firstWeekday:p.firstWeekday.rawValue,width:size.width,height:size.height))
        }
        for theme in ThemeName.allCases {
            for profile in DayWeekProfile.allCases {
                let name=String(profile.rawValue.dropFirst("calendar.".count))
                let context=profile == .dayCard || profile == .dayFolio ? baseDay : baseWeek
                var modes=["structure","highlight","annotation"]
                if profile == .dayFolio || profile == .weekGrid { modes.append("content") }
                for mode in modes {
                    try emit("\(name)-\(mode)-\(theme.rawValue)",profile:profile,context:context,mode:mode,theme:theme)
                    if profile == .weekStrip {
                        try emit("week-strip-vertical-\(mode)-\(theme.rawValue)",profile:profile,context:context,mode:mode,theme:theme,orientation:.vertical)
                    }
                }
            }
        }
        try emit("edge-leap-de",profile:.dayFolio,context:.day(day(2024,2,29)),mode:"content",theme:.editorial,locale:.deDE)
        try emit("edge-display-us",profile:.weekStrip,context:.displayWeek(containing:day(2027,1,1)),mode:"highlight",theme:.botanical)
        try emit("edge-iso53-gb",profile:.weekGrid,context:.isoWeek(date(.week(weekYear:2020,week:53))),mode:"content",theme:.modernist,locale:.enGB)
        try emit("edge-display-de",profile:.weekStrip,context:.displayWeek(containing:day(2027,1,1)),mode:"annotation",theme:.midnight,locale:.deDE,first:.sunday)
        try emit("edge-fr-grid",profile:.weekGrid,context:.displayWeek(containing:day(2024,3,1)),mode:"content",theme:.editorial,locale:.frFR)
        try emit("edge-leap-fr",profile:.dayCard,context:.day(day(2024,2,29)),mode:"structure",theme:.monochrome,locale:.frFR)
        let encoder=JSONEncoder();encoder.outputFormatting=[.prettyPrinted,.sortedKeys,.withoutEscapingSlashes]
        try encoder.encode(Manifest(revision:"TG07-R0",entries:entries)).write(to:directory.appendingPathComponent("manifest.json"),options:.atomic)
        print("DAY_WEEK_SPECIMENS=\(entries.count)")
    }
    #endif
}
