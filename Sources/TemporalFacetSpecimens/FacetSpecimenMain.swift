import Foundation
import TemporalCore
import TemporalFoundation
import TemporalDesign
import TemporalGraphics
import TemporalSVG

private enum SpecimenError: Error { case arguments, platform, nonemptyOutput }
private struct Entry: Codable {
    let id,profile,mode,theme,locale,firstWeekday: String
    let startYear,startMonth,monthCount,days: Int
    let width,height: Double
}
private struct Manifest: Codable { let revision: String; let entries: [Entry] }

@main
struct FacetSpecimenMain {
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
        let fm = FileManager.default
        if fm.fileExists(atPath:directory.path),
           !(try fm.contentsOfDirectory(atPath:directory.path)).isEmpty { throw SpecimenError.nonemptyOutput }
        let svgDirectory = directory.appendingPathComponent("SVG",isDirectory:true)
        try fm.createDirectory(at:svgDirectory,withIntermediateDirectories:true)
        let fonts = try PinnedCoreTextFonts.bundled()
        let renderer = MonthFacetRenderer(tokens:try DesignTokens.atlas(),measurer:fonts)
        var entries: [Entry] = []
        func date(_ g: DateGranule) throws -> CivilDate { try CivilDate(calendarSystem:.gregorianISO,granule:g) }
        func months(_ y: Int,_ m: Int,_ endY: Int,_ endM: Int) throws -> MonthFacetPeriod {
            .months(try CivilDateRange(first:date(.month(year:y,month:m)),last:date(.month(year:endY,month:endM))))
        }
        let periods: [(String,MonthFacetPeriod,Int,Int,Int)] = [
            ("multi-month",try months(2026,11,2027,1),2026,11,3),
            ("quarter",.quarter(try date(.quarter(year:2026,quarter:4))),2026,10,3),
            ("half-year",.halfYear(year:try date(.year(2026)),half:.second),2026,7,6),
            ("year",.year(try date(.year(2024))),2024,1,12)
        ]
        func emit(_ id: String,period: MonthFacetPeriod,startYear: Int,startMonth: Int,count: Int,
                  modeName: String,theme: ThemeName,locale: String = "en_US",first: Weekday = .monday) throws {
            let bridge = CalendarBridge(localeIdentifier:locale,displayFirstWeekday:first)
            let p = try MonthFacetProjection(period:period,bridge:bridge,mutedWeekdays:[.saturday,.sunday])
            let days = p.days
            let seam = try bridge.coverage(of:p.months[0].month).last
            let mode: MonthFacetMode
            switch modeName {
            case "highlight":
                mode = .highlight(days:[days[10],days[days.count-10]],ranges:[
                    try CivilDateRange(first:bridge.day(after:days[0],offset:-1),last:days[1]),
                    try CivilDateRange(first:bridge.day(after:seam,offset:-1),last:bridge.day(after:seam,offset:2)),
                    try CivilDateRange(first:days[days.count-2],last:bridge.day(after:days[days.count-1]))
                ])
            case "annotation":
                mode = .annotation([days[0]:[.accent],days[10]:[.accent,.warm,.secondary],days[days.count-1]:[.warm,.secondary]])
            default: mode = .structure
            }
            let rows = (count+min(3,count)-1)/min(3,count)
            let size = Size(width:900,height:rows == 1 ? 410 : rows == 2 ? 680 : rows == 3 ? 940 : 1200)
            let scene = try renderer.scene(projection:p,mode:mode,theme:theme,size:size)
            try fonts.renderOutlined(scene).write(to:svgDirectory.appendingPathComponent(id+".svg"),atomically:true,encoding:.utf8)
            entries.append(Entry(id:id,profile:p.profile.rawValue,mode:modeName,theme:theme.rawValue,
                                 locale:locale,firstWeekday:first == .monday ? "monday" : "sunday",
                                 startYear:startYear,startMonth:startMonth,monthCount:count,days:days.count,
                                 width:size.width,height:size.height))
        }
        for (name,period,y,m,count) in periods {
            for theme in ThemeName.allCases {
                for mode in ["structure","highlight","annotation"] {
                    try emit("\(name)-\(mode)-\(theme.rawValue)",period:period,startYear:y,startMonth:m,count:count,modeName:mode,theme:theme)
                }
            }
        }
        try emit("edge-sunday-first",period:.year(date(.year(2021))),startYear:2021,startMonth:1,count:12,modeName:"structure",theme:.botanical,locale:"de_DE",first:.sunday)
        try emit("edge-two-months",period:months(2020,8,2020,9),startYear:2020,startMonth:8,count:2,modeName:"annotation",theme:.modernist)
        try emit("edge-five-months",period:months(2023,11,2024,3),startYear:2023,startMonth:11,count:5,modeName:"highlight",theme:.midnight)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted,.sortedKeys,.withoutEscapingSlashes]
        try encoder.encode(Manifest(revision:"TG06-R0",entries:entries)).write(to:directory.appendingPathComponent("manifest.json"),options:.atomic)
        print("FACET_SPECIMENS=\(entries.count)")
    }
    #endif
}
