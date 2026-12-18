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
    let fiscalStartYear,fiscalStartMonth,fiscalIndex,fiscalLabelYear: Int
    let fiscalKind,fiscalNaming: String
    let width,height: Double
}
private struct Manifest: Codable { let revision: String; let entries: [Entry] }

@main
struct FiscalSpecimenMain {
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
        let year = try FiscalYear(calendar:FiscalCalendar(startMonth:4),startYear:2023)
        let periods: [(String,FiscalPeriod)] = [
            ("fiscal-quarter",.quarter(try FiscalQuarter(year:year,quarter:4))),
            ("fiscal-half-year",.halfYear(try FiscalHalfYear(year:year,half:2))),
            ("fiscal-year",.year(year))
        ]
        func emit(_ id: String,period: FiscalPeriod,naming: FiscalYearNaming,
                  modeName: String,theme: ThemeName,locale: GregorianPresentationLocale = .enGB,
                  first: Weekday? = nil) throws {
            let presentation = try GregorianPresentation(locale:locale,firstWeekday:first)
            let bridge = presentation.bridge
            let p = try MonthFacetProjection(period:.fiscal(period,naming:naming),bridge:bridge,mutedWeekdays:[.saturday,.sunday])
            guard let month = p.months.first?.month, case let .month(startYear,startMonth) = month.granule else {
                throw SpecimenError.arguments
            }
            let count = p.months.count, fy = period.fiscalYear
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
                                 locale:locale.rawValue,firstWeekday:presentation.firstWeekday == .monday ? "monday" : "sunday",
                                 startYear:startYear,startMonth:startMonth,monthCount:count,days:days.count,
                                 fiscalStartYear:fy.startYear,fiscalStartMonth:fy.calendar.startMonth,
                                 fiscalIndex:period.index,fiscalLabelYear:fy.labelYear(naming),
                                 fiscalKind:period.kind.rawValue,fiscalNaming:naming.rawValue,
                                 width:size.width,height:size.height))
        }
        for (name,period) in periods {
            for theme in ThemeName.allCases {
                for mode in ["structure","highlight","annotation"] {
                    try emit("\(name)-\(mode)-\(theme.rawValue)",period:period,naming:.endYear,modeName:mode,theme:theme)
                }
            }
        }
        let oct = try FiscalYear(calendar:FiscalCalendar(startMonth:10),startYear:2026)
        let jan = try FiscalYear(calendar:FiscalCalendar(startMonth:1),startYear:2026)
        let dec = try FiscalYear(calendar:FiscalCalendar(startMonth:12),startYear:2023)
        let jul = try FiscalYear(calendar:FiscalCalendar(startMonth:7),startYear:2026)
        try emit("edge-start-label-de",period:.year(oct),naming:.startYear,modeName:"structure",theme:.botanical,locale:.deDE)
        try emit("edge-january-us",period:.year(jan),naming:.endYear,modeName:"structure",theme:.modernist,locale:.enUS)
        try emit("edge-december-fr",period:.quarter(FiscalQuarter(year:dec,quarter:1)),naming:.endYear,modeName:"highlight",theme:.editorial,locale:.frFR)
        try emit("edge-july-override",period:.halfYear(FiscalHalfYear(year:jul,half:2)),naming:.startYear,modeName:"annotation",theme:.midnight,locale:.deDE,first:.sunday)
        try emit("edge-naming-pair",period:.year(year),naming:.startYear,modeName:"structure",theme:.editorial)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted,.sortedKeys,.withoutEscapingSlashes]
        try encoder.encode(Manifest(revision:"TG08-R0",entries:entries)).write(to:directory.appendingPathComponent("manifest.json"),options:.atomic)
        print("FISCAL_SPECIMENS=\(entries.count)")
    }
    #endif
}
