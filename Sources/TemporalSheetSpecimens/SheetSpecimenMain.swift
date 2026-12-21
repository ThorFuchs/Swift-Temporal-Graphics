import Foundation
import TemporalCore
import TemporalFoundation
import TemporalDesign
import TemporalGraphics
import TemporalSVG

private enum SpecimenError: Error { case arguments, platform, nonemptyOutput }
private struct Entry: Codable {
    let id, preset, medium, locale, firstWeekday, theme, status: String
    let year, month, stage: Int
    let width, height, u, uStar: Double
    let reserved: [String]
    let weekdayForm: String?
    let titleAbbreviated: Bool
    let suggestion: String?
    let deficit: [String: Double]
    let cellWidth, cellHeight: Double?
    /// Placed band ratio (TG10c), after any stage-3c flattening.
    let bandRatio: Double?
    let zones: [String]
}
private struct Manifest: Codable { let revision: String; let entries: [Entry] }

/// TG10a month-sheet specimens: SVG (text as outlines), the A3 print sample
/// as PDF, and a manifest with every layout report, refusals included.
@main
struct SheetSpecimenMain {
    static func main() throws {
        #if os(macOS)
        guard CommandLine.arguments.count == 2 else { throw SpecimenError.arguments }
        try run(directory:URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true))
        #else
        throw SpecimenError.platform
        #endif
    }

    #if os(macOS)
    private static func run(directory: URL) throws {
        let fm = FileManager.default
        if fm.fileExists(atPath:directory.path),
           !(try fm.contentsOfDirectory(atPath:directory.path)).isEmpty { throw SpecimenError.nonemptyOutput }
        let svg = directory.appendingPathComponent("SVG",isDirectory:true)
        try fm.createDirectory(at:svg,withIntermediateDirectories:true)
        let fonts = try PinnedCoreTextFonts.bundled(catalogFaces:SheetTypefaces.standard(for:.screen).all.union(SheetTypefaces.standard(for:.print(viewingDistance:1.5)).all))
        let renderer = MonthSheetRenderer(tokens:try DesignTokens.atlas(),measurer:fonts)
        var entries: [Entry] = []
        func emit(_ id: String,year: Int,month: Int,preset: SheetPreset,medium: SheetMedium = .screen,
                  width: Double,height: Double,locale: String = "de_DE",first: Weekday = .monday,
                  theme: ThemeName = .modernist,pdf: Bool = false) throws {
            let bridge = CalendarBridge(localeIdentifier:locale,displayFirstWeekday:first)
            let sheet = try SheetMonth(month:CivilDate(calendarSystem:.gregorianISO,granule:.month(year:year,month:month)),bridge:bridge)
            let mediumName: String
            switch medium { case .screen: mediumName = "screen"; case let .print(d): mediumName = "print-\(d)m" }
            func zoneNames(_ g: MonthSheetGeometry) -> [String] {
                var names: [String] = []
                if let band = g.band { names.append("band@\(band.ratio)") }
                if let side = g.side { names.append("side@\(side.ratio)") }
                if g.marker != nil { names.append("marker") }
                if let frame = g.frame {
                    let corners = frame.corners.map(\.rawValue).joined(separator:",")
                    names.append("frame-\(frame.style.rawValue)" + (corners.isEmpty ? "" : "+"+corners))
                }
                return names
            }
            func entry(_ r: SheetLayoutReport,_ g: MonthSheetGeometry?) -> Entry {
                Entry(id:id,preset:preset.id,medium:mediumName,locale:locale,firstWeekday:first == .monday ? "monday" : "sunday",
                      theme:theme.rawValue,status:r.status.rawValue,year:year,month:month,stage:r.stage,
                      width:width,height:height,u:r.u,uStar:r.uStar,reserved:r.reserved.map(\.rawValue),
                      weekdayForm:r.weekdayForm?.rawValue,titleAbbreviated:r.titleAbbreviated,suggestion:r.suggestion,
                      deficit:Dictionary(uniqueKeysWithValues:r.deficit.map { ($0.key.rawValue,$0.value) }),
                      cellWidth:g?.cellWidth,cellHeight:g?.cellHeight,bandRatio:g?.band?.ratio,
                      zones:g.map(zoneNames) ?? [])
            }
            do {
                let layout = try renderer.layout(month:sheet,preset:preset,medium:medium,size:Size(width:width,height:height))
                let scene = try renderer.scene(layout,theme:theme)
                try fonts.renderOutlined(scene).write(to:svg.appendingPathComponent(id+".svg"),atomically:true,encoding:.utf8)
                if pdf { try fonts.renderPDF(scene).write(to:directory.appendingPathComponent(id+".pdf"),options:.atomic) }
                entries.append(entry(layout.report,layout.geometry))
            } catch let SheetLayoutError.doesNotFit(report) {
                entries.append(entry(report,nil))
            }
        }
        try emit("compact-360-dec-2026",year:2026,month:12,preset:.compact,width:360,height:360)
        try emit("compact-300-dec-2026",year:2026,month:12,preset:.compact,width:300,height:300)
        try emit("compact-230-dec-2026",year:2026,month:12,preset:.compact,width:230,height:230)
        try emit("compact-164-bottleneck",year:2026,month:12,preset:.compact,width:164,height:172)
        try emit("compact-wide-2to1",year:2026,month:12,preset:.compact,width:720,height:360)
        try emit("compact-midnight",year:2026,month:12,preset:.compact,width:360,height:360,theme:.midnight)
        try emit("generous-720x480",year:2026,month:12,preset:.generous,width:720,height:480)
        try emit("generous-1200x600",year:2026,month:12,preset:.generous,width:1200,height:600,theme:.editorial)
        var natural6 = SheetPreset.compact; natural6.rows = .natural6; natural6.id = "month-compact-natural6"
        try emit("natural6-feb-2021",year:2021,month:2,preset:natural6,width:300,height:320)
        try emit("natural6-aug-2020",year:2020,month:8,preset:natural6,width:300,height:320)
        try emit("fill-feb-2021",year:2021,month:2,preset:.compact,width:300,height:320)
        try emit("sunday-start-jan-2021",year:2021,month:1,preset:.compact,width:360,height:400,locale:"en_US",first:.sunday)
        try emit("french-sept-2026",year:2026,month:9,preset:.compact,width:300,height:340,locale:"fr_FR",theme:.botanical)
        try emit("wall-a3-dec-2026",year:2026,month:12,preset:.wallPrint,medium:.print(viewingDistance:1.5),
                 width:841.89,height:1190.55,theme:.editorial,pdf:true)
        try emit("wall-a4-dec-2026",year:2026,month:12,preset:.wallPrint,medium:.print(viewingDistance:1.5),
                 width:595.28,height:841.89,theme:.editorial)
        // TG10c: decoration zones with month-artwork placeholders (§9).
        typealias D = SheetDecoration
        try emit("deco-wall-a3-band-3to1",year:2026,month:12,preset:SheetPreset.wallPrint.decorated(D(band:D.Band(ratio:3))),
                 medium:.print(viewingDistance:1.5),width:841.89,height:1190.55,theme:.editorial,pdf:true)
        try emit("deco-compact-band-4to1",year:2026,month:1,preset:SheetPreset.compact.decorated(D(band:D.Band(ratio:4))),
                 width:420,height:520)
        try emit("deco-compact-band-between",year:2026,month:7,
                 preset:SheetPreset.compact.decorated(D(band:D.Band(ratio:4,anchor:.between,density:.airy))),width:420,height:560)
        try emit("deco-compact-band-compressed",year:2026,month:2,preset:SheetPreset.compact.decorated(D(band:D.Band(ratio:3))),
                 width:520,height:330)
        try emit("deco-generous-side-1to1",year:2026,month:8,preset:SheetPreset.generous.decorated(D(side:D.Side(ratio:1))),
                 width:900,height:420,theme:.editorial)
        try emit("deco-compact-side-2to3",year:2026,month:4,
                 preset:SheetPreset.compact.decorated(D(side:D.Side(ratio:2.0/3,edge:.right))),width:620,height:400)
        try emit("deco-compact-marker",year:2026,month:3,preset:SheetPreset.compact.decorated(D(marker:D.Marker())),
                 width:390,height:360)
        try emit("deco-wall-a4-frame-corner",year:2026,month:5,
                 preset:SheetPreset.wallPrint.decorated(D(frame:D.Frame(corners:[.topRight]))),
                 medium:.print(viewingDistance:1.5),width:595.28,height:841.89,theme:.editorial)
        try emit("deco-compact-frame-four-corners",year:2026,month:10,
                 preset:SheetPreset.compact.decorated(D(frame:D.Frame(corners:Set(SheetCorner.allCases)))),width:460,height:500)
        try emit("deco-compact-frame-band",year:2026,month:6,
                 preset:SheetPreset.compact.decorated(D(band:D.Band(ratio:4),frame:D.Frame(style:.band))),width:460,height:600)
        try emit("deco-midnight-band",year:2026,month:12,preset:SheetPreset.compact.decorated(D(band:D.Band(ratio:3))),
                 width:400,height:500,theme:.midnight)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted,.sortedKeys,.withoutEscapingSlashes]
        try encoder.encode(Manifest(revision:"TG10c",entries:entries)).write(to:directory.appendingPathComponent("manifest.json"),options:.atomic)
        print("SHEET_SPECIMENS=\(entries.count)")
    }
    #endif
}
