import Foundation
import TemporalCore
import TemporalFoundation
import TemporalDesign
import TemporalGraphics
import TemporalSVG

private enum SpecimenError: Error { case arguments, platform, nonemptyOutput }
private struct Entry: Codable {
    let id,profile,mode,theme,locale,firstWeekday: String
    let year,month,rows,days: Int
    let width,height: Double
}
private struct Manifest: Codable { let revision: String; let entries: [Entry] }

@main
struct SpecimenMain {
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
        let renderer = MonthRenderer(tokens:try DesignTokens.atlas(),measurer:fonts)
        var entries: [Entry] = []
        func date(_ year: Int,_ month: Int,_ day: Int) throws -> CivilDate {
            try CivilDate(calendarSystem:.gregorianISO,granule:.day(year:year,month:month,day:day))
        }
        func december(_ day: Int) throws -> CivilDate { try date(2026,12,day) }
        let selection = MonthContentMode.highlight(days:[try december(16)],ranges:[
            try CivilDateRange(first:december(7),last:december(9)),
            try CivilDateRange(first:december(24),last:december(26))
        ])
        let annotations = MonthContentMode.annotation([
            try december(4):[.accent],try december(9):[.accent],
            try december(16):[.accent,.warm,.secondary],try december(24):[.accent],
            try december(25):[.accent],try december(26):[.accent]
        ])
        let contents = MonthContentMode.content([
            try december(4):"Museum",try december(9):"Book fair",
            try december(16):"Exhibition\nopening",try december(24):"Winter\nconcert",
            try december(25):"Family",try december(26):"Walk"
        ])
        func emit(_ id: String,profile: MonthProfile,mode: MonthContentMode,modeName: String,
                  theme: ThemeName,year: Int = 2026,month: Int = 12,locale: String = "en_US",
                  first: Weekday = .monday,size: Size) throws {
            let monthDate = try CivilDate(calendarSystem:.gregorianISO,granule:.month(year:year,month:month))
            let projection = try MonthProjection(month:monthDate,bridge:CalendarBridge(localeIdentifier:locale,displayFirstWeekday:first),
                                                 mutedWeekdays:[.saturday,.sunday])
            let scene = try renderer.scene(projection:projection,profile:profile,mode:mode,theme:theme,size:size)
            let svg = try fonts.renderOutlined(scene)
            try svg.write(to:svgDirectory.appendingPathComponent(id+".svg"),atomically:true,encoding:.utf8)
            entries.append(Entry(id:id,profile:profile.rawValue,mode:modeName,theme:theme.rawValue,
                                 locale:locale,firstWeekday:first == .monday ? "monday" : "sunday",
                                 year:year,month:month,rows:projection.rows,
                                 days:projection.cells.filter{ if case .day = $0 { return true };return false }.count,
                                 width:size.width,height:size.height))
        }
        for theme in ThemeName.allCases {
            for profile in [MonthProfile.grid,.folio] {
                let profileName = profile == .grid ? "grid" : "folio"
                let size = Size(width:800,height:profile == .grid ? 480 : 590)
                var modes: [(String,MonthContentMode)] = [("structure",.structure),("highlight",selection),("annotation",annotations)]
                if profile == .folio { modes.append(("content",contents)) }
                for (name,mode) in modes {
                    try emit("\(profileName)-\(name)-\(theme.rawValue)",profile:profile,mode:mode,modeName:name,theme:theme,size:size)
                }
            }
        }
        try emit("edge-four-rows",profile:.grid,mode:.structure,modeName:"structure",theme:.editorial,year:2021,month:2,size:Size(width:800,height:480))
        try emit("edge-six-rows",profile:.grid,mode:.structure,modeName:"structure",theme:.editorial,year:2020,month:8,size:Size(width:800,height:560))
        try emit("edge-leap-year",profile:.grid,mode:.structure,modeName:"structure",theme:.modernist,year:2024,month:2,size:Size(width:800,height:480))
        try emit("edge-sunday-first",profile:.grid,mode:.structure,modeName:"structure",theme:.botanical,first:.sunday,size:Size(width:800,height:480))
        try emit("edge-german-print",profile:.folio,mode:contents,modeName:"content",theme:.editorial,
                 locale:"de_DE",size:Size(width:1122.51968503937,height:793.700787401575))
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted,.sortedKeys,.withoutEscapingSlashes]
        let payload = try encoder.encode(Manifest(revision:"TG05-R0",entries:entries))
        try payload.write(to:directory.appendingPathComponent("manifest.json"),options:.atomic)
        print("NATIVE_SPECIMENS=\(entries.count)")
    }
    #endif
}
