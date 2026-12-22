import Foundation
#if os(macOS)
import CryptoKit
#endif
import TemporalCore
import TemporalFoundation
import TemporalDesign
import TemporalGraphics
import TemporalSVG
import TemporalCalendarPresets

private enum SpecimenError: Error { case arguments, platform, nonemptyOutput, illustration(String) }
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
    /// Supplied month artwork (TG10c): source identity, or nil for a placeholder.
    let artwork: String?
}
/// TG10b year view: column choice, shared u and the compensation applied.
private struct YearEntry: Codable {
    let id, preset, medium, mode, theme, status: String
    let year, columns, stage: Int
    let width, height, u: Double
    let candidates: [String: Double]
    let zones: [String]
    /// Edition slug of the month artwork, or nil for placeholders.
    let artwork: String?
}
private struct Manifest: Codable { let revision: String; let entries: [Entry]; let years: [YearEntry] }

/// TG10a month-sheet specimens: SVG (text as outlines), the A3 print sample
/// as PDF, and a manifest with every layout report, refusals included.
@main
struct SheetSpecimenMain {
    static func main() throws {
        #if os(macOS)
        let args = Array(CommandLine.arguments.dropFirst())
        guard args.count == 1 || (args.count == 3 && args[1] == "--illustrations") else { throw SpecimenError.arguments }
        try run(directory:URL(fileURLWithPath:args[0],isDirectory:true),
                illustrations:args.count == 3 ? URL(fileURLWithPath:args[2],isDirectory:true) : nil)
        #else
        throw SpecimenError.platform
        #endif
    }

    #if os(macOS)
    /// Reads one motif of a Swift-Illustrations checkout: catalog entry, delivery
    /// bytes verified against the catalog's SHA-256, focal point and German title.
    private static func artwork(_ root: URL,slug: String,month: Int) throws -> SheetArtwork {
        func json(_ url: URL) throws -> [String: Any] {
            guard let value = try JSONSerialization.jsonObject(with:Data(contentsOf:url)) as? [String: Any]
            else { throw SpecimenError.illustration(url.lastPathComponent) }
            return value
        }
        let editions = try json(root.appendingPathComponent("Tools/editions.json"))["editions"] as? [[String: Any]] ?? []
        guard let target = editions.first(where:{ $0["slug"] as? String == slug })?["target"] as? String
        else { throw SpecimenError.illustration(slug) }
        let catalog = try json(root.appendingPathComponent("Sources/IllustrationCatalog/Catalog/\(slug)-1.0.0.json"))
        guard let motif = (catalog["motifs"] as? [[String: Any]])?.first(where:{ $0["ordinal"] as? Int == month }),
              let id = motif["id"] as? String,
              let variant = (motif["variants"] as? [[String: Any]])?.first,
              let file = (variant["files"] as? [[String: Any]])?.first(where:{ $0["role"] as? String == "delivery" }),
              let path = file["path"] as? String, let digest = file["sha256"] as? String
        else { throw SpecimenError.illustration("\(slug) \(month)") }
        let data = try Data(contentsOf:root.appendingPathComponent("Sources/\(target)/Media/\(path)"))
        guard SHA256.hash(data:data).map({ String(format:"%02x",$0) }).joined() == digest
        else { throw SpecimenError.illustration("digest \(slug) \(month)") }
        let placement = variant["placement"] as? [String: Any]
        let focal = placement?["focalPoint"] as? [String: Double]
        let title = (motif["titles"] as? [String: String])?["de"]
        // The calm area for a title over the picture, with its proofed ink (catalog role "title").
        var safe: SheetSafeArea?
        if let area = (placement?["safeAreas"] as? [[String: Any]])?.first(where:{ $0["role"] as? String == "title" }),
           let rect = area["rect"] as? [String: Double], let ink = area["proofInk"] as? String,
           let x = rect["x"], let y = rect["y"], let w = rect["width"], let h = rect["height"] {
            safe = try SheetSafeArea(rect:Rect(x:x,y:y,width:w,height:h),ink:ink)
        }
        return try SheetArtwork(data:data,focalPoint:Point(x:focal?["x"] ?? 0.5,y:focal?["y"] ?? 0.5),title:title,
                                identity:"\(id)@\(catalog["edition"].map { "\($0)" } ?? "")#\(digest.prefix(12))",
                                titleSafeArea:safe)
    }

    private static func run(directory: URL,illustrations: URL?) throws {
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
                  theme: ThemeName = .modernist,pdf: Bool = false,artwork: SheetArtwork? = nil) throws {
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
                      zones:g.map(zoneNames) ?? [],artwork:artwork?.identity)
            }
            do {
                let layout = try renderer.layout(month:sheet,preset:preset,medium:medium,size:Size(width:width,height:height))
                let scene = try renderer.scene(layout,theme:theme,artwork:artwork.map { [.band:$0] } ?? [:])
                if let artwork {
                    let warnings = try layout.qualify(artwork:[.band:artwork],medium:medium)
                    print("QUALIFY \(id) \(warnings.isEmpty ? "ok" : warnings.map { "\($0)" }.joined(separator:"; ")) titleInArtwork=\(layout.report.titleInArtwork)")
                }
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
        // Month artwork from Swift-Illustrations (3:1 seasonal headers) in the band slot.
        if let root = illustrations {
            let band3 = D(band:D.Band(ratio:3))
            try emit("art-wall-a3-dec-botanical",year:2026,month:12,preset:SheetPreset.wallPrint.decorated(band3),
                     medium:.print(viewingDistance:1.5),width:841.89,height:1190.55,theme:.editorial,pdf:true,
                     artwork:Self.artwork(root,slug:"botanical-watercolor",month:12))
            try emit("art-wall-a4-oct-apple-tree",year:2026,month:10,preset:SheetPreset.wallPrint.decorated(band3),
                     medium:.print(viewingDistance:1.5),width:595.28,height:841.89,theme:.editorial,
                     artwork:Self.artwork(root,slug:"old-apple-tree",month:10))
            try emit("art-compact-jan-alpine",year:2026,month:1,preset:SheetPreset.compact.decorated(band3),
                     width:420,height:520,artwork:Self.artwork(root,slug:"alpine-reverie",month:1))
            try emit("art-compact-apr-wildlife",year:2026,month:4,preset:SheetPreset.compact.decorated(band3),
                     width:420,height:520,artwork:Self.artwork(root,slug:"gentle-wildlife",month:4))
            try emit("art-compact-jul-mediterranean-frame",year:2026,month:7,
                     preset:SheetPreset.compact.decorated(D(band:D.Band(ratio:3),frame:D.Frame(corners:[.bottomLeft,.bottomRight]))),
                     width:460,height:620,artwork:Self.artwork(root,slug:"mediterranean-light",month:7))
            try emit("art-compact-mar-fuji-between",year:2026,month:3,
                     preset:SheetPreset.compact.decorated(D(band:D.Band(ratio:3,anchor:.between))),width:420,height:600,
                     artwork:Self.artwork(root,slug:"twelve-faces-of-fuji",month:3))
            try emit("art-compact-feb-harvest-4to1",year:2026,month:2,preset:SheetPreset.compact.decorated(band3),
                     width:520,height:330,artwork:Self.artwork(root,slug:"seasonal-harvest",month:2))
            try emit("art-midnight-dec-polar",year:2026,month:12,preset:SheetPreset.compact.decorated(band3),
                     width:400,height:500,theme:.midnight,artwork:Self.artwork(root,slug:"polar-lights",month:12))
            try emit("art-generous-sep-woodland",year:2026,month:9,preset:SheetPreset.generous.decorated(band3),
                     width:960,height:640,theme:.editorial,artwork:Self.artwork(root,slug:"woodland-whispers",month:9))
            // Step 4: the title in the calm area of the picture (opt-in), name over year in the proofed ink.
            func titled(_ art: SheetArtwork,ratio: Double = 3) -> SheetDecoration {
                var band = D.Band(ratio:ratio); band.titleArea = art.titleArea; return D(band:band)
            }
            let botanical = try Self.artwork(root,slug:"botanical-watercolor",month:12)
            try emit("title-wall-a3-dec-botanical",year:2026,month:12,preset:SheetPreset.wallPrint.decorated(titled(botanical)),
                     medium:.print(viewingDistance:1.5),width:841.89,height:1190.55,theme:.editorial,pdf:true,artwork:botanical)
            let alpine = try Self.artwork(root,slug:"alpine-reverie",month:1)
            try emit("title-compact-jan-alpine",year:2027,month:1,preset:SheetPreset.compact.decorated(titled(alpine)),
                     width:420,height:520,theme:.editorial,artwork:alpine)
            let fuji = try Self.artwork(root,slug:"twelve-faces-of-fuji",month:3)
            try emit("title-generous-mar-fuji",year:2027,month:3,preset:SheetPreset.generous.decorated(titled(fuji)),
                     width:900,height:640,theme:.editorial,artwork:fuji)
        }
        // TG10b: year views, one u for twelve tiles (§7.2, §10).
        let years = YearSheetRenderer(tokens:try DesignTokens.atlas(),measurer:fonts)
        var yearEntries: [YearEntry] = []
        func emitYear(_ id: String,year: Int = 2027,preset: YearSheetPreset,medium: SheetMedium = .screen,
                      width: Double,height: Double,mode: YearSheetMode = .sheet,theme: ThemeName = .editorial,
                      pdf: Bool = false,edition: String? = nil,marks: SheetMarks = SheetMarks()) throws {
            let months = try YearSheetRenderer.months(year:year,bridge:CalendarBridge(localeIdentifier:"de_DE",displayFirstWeekday:.monday))
            let layout = try years.layout(months:months,preset:preset,medium:medium,size:Size(width:width,height:height),mode:mode)
            var art: [Int: SheetArtwork] = [:]
            if let edition, let root = illustrations {
                for m in 1...12 { art[m] = try Self.artwork(root,slug:edition,month:m) }
            }
            let scene = try years.scene(layout,theme:theme,artwork:art,marks:marks)
            try fonts.renderOutlined(scene).write(to:svg.appendingPathComponent(id+".svg"),atomically:true,encoding:.utf8)
            if pdf { try fonts.renderPDF(scene).write(to:directory.appendingPathComponent(id+".pdf"),options:.atomic) }
            let mediumName: String
            switch medium { case .screen: mediumName = "screen"; case let .print(d): mediumName = "print-\(d)m" }
            let d = preset.tile.decoration
            var zones: [String] = []
            if let band = layout.geometry.tiles[0].layout.geometry.band { zones.append("band@\(band.ratio)") }
            if let side = d.side { zones.append("side@\(side.ratio)") }
            let r = layout.report
            yearEntries.append(YearEntry(id:id,preset:preset.id,medium:mediumName,mode:r.mode.rawValue,theme:theme.rawValue,
                                         status:r.tile.status.rawValue,year:year,columns:r.columns,stage:r.tile.stage,
                                         width:width,height:layout.geometry.size.height,u:layout.geometry.u,
                                         candidates:Dictionary(uniqueKeysWithValues:r.candidates.map { ("\($0.columns)",$0.uStarCompensated) }),
                                         zones:zones,artwork:art.isEmpty ? nil : edition))
        }
        let near = SheetMedium.print(viewingDistance:0.75)
        try emitYear("year-plain-600x800",preset:.screen,width:600,height:800,theme:.modernist)
        try emitYear("year-a3-band-4to1",preset:YearSheetPreset.print.decorated(D(band:D.Band(ratio:4))),medium:near,
                     width:841.89,height:1190.55,pdf:true,edition:"botanical-watercolor")
        try emitYear("year-a3-landscape-band-3to1",preset:YearSheetPreset.print.decorated(D(band:D.Band(ratio:3))),medium:near,
                     width:1190.55,height:841.89,edition:"alpine-reverie")
        try emitYear("year-tablet-side-1to1",preset:YearSheetPreset.screen.decorated(D(side:D.Side(ratio:1))),
                     width:1024,height:1366)
        try emitYear("year-scroll-375",preset:.screen,width:375,height:0,mode:.scroll,theme:.modernist)
        var single = YearSheetPreset.screen.decorated(D(side:D.Side(ratio:2.0/3))); single.columns = [1]
        try emitYear("year-scroll-390-side-2to3",preset:single,width:390,height:0,mode:.scroll)
        try emitYear("year-midnight-band-3to1",preset:YearSheetPreset.screen.decorated(D(band:D.Band(ratio:3))),
                     width:1200,height:700,theme:.midnight,edition:"polar-lights")
        // Step 3: holidays (Observance R2, rule projections admitted) and marks.
        let observances = try CalendarPresetSeries.bundled(edition:.r2)
        func holidays(_ preset: String,_ first: (Int,Int,Int),_ last: (Int,Int,Int),language: String = "de") throws -> [CivilDate: [String]] {
            func day(_ v: (Int,Int,Int)) throws -> CivilDate { try CivilDate(calendarSystem:.gregorianISO,granule:.day(year:v.0,month:v.1,day:v.2)) }
            let events = try observances.events(presetID:preset,in:CivilDateRange(first:day(first),last:day(last)),
                                                admission:.includeRuleProjections)
            let note = SheetMarks.substituteNote(language:language)
            return Dictionary(grouping:events,by:{ $0.event.day }).mapValues { list in
                list.map { $0.event.occurrence == .substitute ? "\($0.event.label) \(note)" : $0.event.label }
            }
        }
        func markedMonth(_ id: String,month: Int,preset: SheetPreset,medium: SheetMedium,width: Double,height: Double,
                         holidayPreset: String,locale: String,marks extra: [CivilDate: [AnnotationMark]],
                         theme: ThemeName = .editorial,artwork: SheetArtwork? = nil) throws {
            let bridge = CalendarBridge(localeIdentifier:locale,displayFirstWeekday:.monday)
            let sheet = try SheetMonth(month:CivilDate(calendarSystem:.gregorianISO,granule:.month(year:2027,month:month)),bridge:bridge)
            let last = try bridge.days(in:sheet.projection.month).count
            let marks = SheetMarks(holidays:try holidays(holidayPreset,(2027,month,1),(2027,month,last),
                                                         language:String(locale.prefix(2))),marks:extra)
            let reserved = preset.reserving(marks:!extra.isEmpty,legend:marks.legendEntries(in:sheet).map(\.text))
            let layout = try renderer.layout(month:sheet,preset:reserved,medium:medium,size:Size(width:width,height:height))
            let scene = try renderer.scene(layout,theme:theme,artwork:artwork.map { [.band:$0] } ?? [:],marks:marks)
            try fonts.renderOutlined(scene).write(to:svg.appendingPathComponent(id+".svg"),atomically:true,encoding:.utf8)
            print("MARKS \(id) u=\(layout.geometry.u) stage=\(layout.report.stage) holidays=\(marks.holidays.count)")
        }
        func d(_ m: Int,_ day: Int) throws -> CivilDate { try CivilDate(calendarSystem:.gregorianISO,granule:.day(year:2027,month:m,day:day)) }
        try markedMonth("marks-wall-a4-may-de",month:5,preset:SheetPreset.wallPrint.decorated(D(band:D.Band(ratio:3))),
                        medium:.print(viewingDistance:1.5),width:595.28,height:841.89,holidayPreset:"de-national",locale:"de_DE",
                        marks:[try d(5,12):[.accent],try d(5,20):[.accent,.warm],try d(5,27):[.secondary]],
                        artwork:illustrations.map { try? Self.artwork($0,slug:"botanical-watercolor",month:5) } ?? nil)
        try markedMonth("marks-compact-dec-gb",month:12,preset:.compact,medium:.screen,width:420,height:520,
                        holidayPreset:"gb-england-wales",locale:"en_GB",marks:[:])
        try markedMonth("marks-compact-may-fr",month:5,preset:.compact,medium:.screen,width:420,height:560,
                        holidayPreset:"fr-national",locale:"fr_FR",marks:[try d(5,14):[.accent,.warm,.secondary]],theme:.botanical)
        try emitYear("year-a3-holidays-de-by",preset:YearSheetPreset.print.decorated(D(band:D.Band(ratio:4))),medium:near,
                     width:841.89,height:1190.55,edition:"botanical-watercolor",
                     marks:SheetMarks(holidays:try holidays("de-by-statewide",(2027,1,1),(2027,12,31))))
        // Step 4: the month list (end of the fallback chain), vertical alignment, flexible extents.
        let lists = MonthListRenderer(tokens:try DesignTokens.atlas(),measurer:fonts)
        func write(_ id: String,_ scene: TemporalScene,_ note: String) throws {
            try fonts.renderOutlined(scene).write(to:svg.appendingPathComponent(id+".svg"),atomically:true,encoding:.utf8)
            print("STEP4 \(id) \(Int(scene.size.width))x\(Int(scene.size.height)) \(note)")
        }
        func sheetMonth(_ year: Int,_ month: Int,locale: String = "de_DE") throws -> SheetMonth {
            try SheetMonth(month:CivilDate(calendarSystem:.gregorianISO,granule:.month(year:year,month:month)),
                           bridge:CalendarBridge(localeIdentifier:locale,displayFirstWeekday:.monday))
        }
        do {
            // The bottleneck of draft E1: compact refuses at 164 × 172 pt, the chain ends in the list.
            let dec = try sheetMonth(2026,12)
            if case let .list(layout,bottleneck) = try MonthSheetLayout.resolve(
                month:dec,preset:.compact,medium:.screen,size:Size(width:164,height:172),measurer:fonts) {
                try write("list-bottleneck-164",try lists.scene(layout,theme:.modernist),
                          "columns=\(layout.geometry.columns) u=\(layout.geometry.u) stage=\(layout.report.stage) after=\(bottleneck.suggestion ?? "-")")
            }
            // A strip calendar with holidays and marks.
            let may = try sheetMonth(2027,5)
            var strip = MonthListPreset.standard
            strip.markReserve = true
            let stripLayout = try MonthListLayout(month:may,preset:strip,medium:.screen,size:Size(width:260,height:980),measurer:fonts)
            let mayMarks = SheetMarks(holidays:try holidays("de-national",(2027,5,1),(2027,5,31)),
                                      marks:[try d(5,12):[.accent],try d(5,20):[.accent,.warm],try d(5,27):[.secondary]])
            try write("list-strip-may-de",try lists.scene(stripLayout,theme:.botanical,marks:mayMarks),
                      "columns=\(stripLayout.geometry.columns) u=\(stripLayout.geometry.u)")
            // Flexible: width only, the height follows (phone 375 pt with a 4:1 band and artwork).
            let jan = try sheetMonth(2027,1)
            let band4 = SheetPreset.compact.decorated(D(band:D.Band(ratio:4)))
            let phone = try MonthSheetLayout(month:jan,preset:band4,medium:.screen,width:.fixed(375),height:.content,measurer:fonts)
            let alpine = illustrations.map { try? Self.artwork($0,slug:"alpine-reverie",month:1) } ?? nil
            try write("flex-width-375-band",try renderer.scene(phone,theme:.editorial,artwork:alpine.map { [.band:$0] } ?? [:]),
                      "u=\(phone.geometry.u) stage=\(phone.report.stage)")
            // Flexible: ranges; the ideal 300 × 300 needs stage 2, the height grows instead.
            let grown = try MonthSheetLayout(month:jan,preset:band4,medium:.screen,width:.range(minimum:280,ideal:300,maximum:480),
                                             height:.range(minimum:260,ideal:300,maximum:600),measurer:fonts)
            try write("flex-range-grow",try renderer.scene(grown,theme:.editorial,artwork:alpine.map { [.band:$0] } ?? [:]),
                      "u=\(grown.geometry.u) stage=\(grown.report.stage)")
            // Folio entries measured in the cells (generous, March 2027, with holidays).
            let mar = try sheetMonth(2027,3)
            let notes: [CivilDate: [String]] = [try d(3,4):["Zahnarzt 9:30"],try d(3,10):["Elternabend"],
                                                try d(3,19):["Abgabe Bericht","Team 14 Uhr"],try d(3,26):["Flug nach Lissabon"]]
            let folio = try renderer.layout(month:mar,preset:SheetPreset.generous.reserving(entries:notes),medium:.screen,
                                            size:Size(width:900,height:640))
            try write("folio-generous-mar-de",try renderer.scene(folio,theme:.editorial,entries:notes),
                      "u=\(folio.geometry.u) stage=\(folio.report.stage)")
            // Vertical alignment: the same tall sheet at top and optical.
            var optical = SheetPreset.compact
            optical.verticalAlignment = .optical
            let feb = try sheetMonth(2027,2)
            for (name,preset) in [("valign-top-360x560",SheetPreset.compact),("valign-optical-360x560",optical)] {
                let layout = try renderer.layout(month:feb,preset:preset,medium:.screen,size:Size(width:360,height:560))
                try write(name,try renderer.scene(layout,theme:.modernist),"gridY=\(layout.geometry.gridY)")
            }
        }
        // Step 5 (TG11, draft E2): day card, day folio, week strip and week grid on the same u.
        do {
            let dayWeek = DayWeekSheetRenderer(tokens:try DesignTokens.atlas(),measurer:fonts)
            let de = CalendarBridge(localeIdentifier:"de_DE",displayFirstWeekday:.monday)
            func civil(_ y: Int,_ m: Int,_ d: Int) throws -> CivilDate {
                try CivilDate(calendarSystem:.gregorianISO,granule:.day(year:y,month:m,day:d))
            }
            func art(_ slug: String,_ month: Int) -> SheetArtwork? {
                illustrations.map { try? Self.artwork($0,slug:slug,month:month) } ?? nil
            }
            func emit5(_ id: String,_ sheet: SheetDayWeek,_ preset: DayWeekSheetPreset,medium: SheetMedium = .screen,
                       width: SheetExtent,height: SheetExtent,content: DayWeekSheetContent = DayWeekSheetContent(),
                       theme: ThemeName = .editorial,artwork: SheetArtwork? = nil,pdf: Bool = false,chain: Bool = false) throws {
                let layout: DayWeekSheetLayout
                var note = ""
                if chain, case let .fixed(w) = width, case let .fixed(h) = height {
                    let resolved = try DayWeekSheetLayout.resolve(sheet:sheet,preset:preset,medium:medium,size:Size(width:w,height:h),
                                                                  content:content,measurer:fonts)
                    layout = resolved.layout
                    note = " after=\(resolved.bottleneck?.suggestion ?? "-")"
                } else {
                    layout = try DayWeekSheetLayout(sheet:sheet,preset:preset,medium:medium,width:width,height:height,
                                                    content:content,measurer:fonts)
                }
                let scene = try dayWeek.scene(layout,theme:theme,artwork:artwork)
                try fonts.renderOutlined(scene).write(to:svg.appendingPathComponent(id+".svg"),atomically:true,encoding:.utf8)
                if pdf { try fonts.renderPDF(scene).write(to:directory.appendingPathComponent(id+".pdf"),options:.atomic) }
                let r = layout.report
                print("STEP5 \(id) \(Int(scene.size.width))x\(Int(scene.size.height)) \(layout.geometry.arrangement.rawValue) u=\(layout.geometry.u) stage=\(r.stage) reserved=\(r.reserved.map(\.rawValue).joined(separator:","))\(note)")
            }
            func band(_ ratio: Double) -> SheetDecoration { SheetDecoration(band:.init(ratio:ratio,ratios:[ratio])) }
            let christmasEve = try SheetDayWeek(day:try civil(2026,12,24),bridge:de)
            let eve = DayWeekSheetContent(holidays:[try civil(2026,12,24):["Heiligabend"]])
            try emit5("day-card-360",christmasEve,.dayCard,width:.fixed(360),height:.fixed(360),content:eve)
            try emit5("day-card-band-dec-botanical",christmasEve,DayWeekSheetPreset.dayCard.decorated(band(3)),
                      width:.fixed(360),height:.fixed(500),content:eve,artwork:art("botanical-watercolor",12))
            try emit5("day-card-widget-170",try SheetDayWeek(day:try civil(2027,1,7),bridge:de),.dayCard,
                      width:.fixed(170),height:.fixed(170),theme:.modernist)
            try emit5("day-card-side-1to1",try SheetDayWeek(day:try civil(2027,3,20),bridge:de),
                      DayWeekSheetPreset.dayCard.decorated(SheetDecoration(side:.init(ratio:1))),
                      width:.fixed(560),height:.fixed(300),theme:.botanical)
            try emit5("day-card-midnight-fr",try SheetDayWeek(day:try civil(2027,7,14),
                                                               bridge:CalendarBridge(localeIdentifier:"fr_FR",displayFirstWeekday:.monday)),
                      .dayCard,width:.fixed(360),height:.fixed(360),
                      content:DayWeekSheetContent(holidays:[try civil(2027,7,14):["Fête nationale"]]),theme:.midnight)
            let monday = try civil(2026,12,21)
            let agenda = DayWeekSheetContent(entries:[monday:[SheetEntry("Team-Runde",time:"9:00"),SheetEntry("Mittag mit Anna",time:"12:30"),
                                                             SheetEntry("Zahnarzt",time:"16:15"),SheetEntry("Paket abholen")]])
            let mondaySheet = try SheetDayWeek(day:monday,bridge:de)
            try emit5("day-folio-720x360",mondaySheet,.dayFolio,width:.fixed(720),height:.fixed(360),content:agenda)
            var stacked = DayWeekSheetPreset.dayFolio
            stacked.arrangement = .stacked
            try emit5("day-folio-375-stacked",mondaySheet,stacked,width:.fixed(375),height:.content,content:agenda)
            try emit5("day-folio-a5-print",mondaySheet,.dayFolio,medium:.print(viewingDistance:0.5),
                      width:.fixed(595.28),height:.fixed(419.53),content:agenda,pdf:true)
            let christmas = try SheetDayWeek(weekContaining:try civil(2026,12,23),bridge:de)
            let holidays = DayWeekSheetContent(holidays:[try civil(2026,12,24):["Heiligabend"],try civil(2026,12,25):["1. Weihnachtstag"],
                                                         try civil(2026,12,26):["2. Weihnachtstag"]],
                                               marks:[try civil(2026,12,22):[.accent],try civil(2026,12,27):[.warm,.secondary]])
            var strip = DayWeekSheetPreset.weekStrip
            strip.markReserve = true
            try emit5("week-strip-720",christmas,strip,width:.fixed(720),height:.content,content:holidays)
            try emit5("week-strip-band-dec",christmas,strip.decorated(band(5)),width:.fixed(720),height:.content,
                      content:holidays,artwork:art("botanical-watercolor",12))
            var vertical = DayWeekSheetPreset.weekStrip
            vertical.arrangement = .vertical
            try emit5("week-strip-375-vertical",christmas,vertical,width:.fixed(375),height:.content,
                      content:DayWeekSheetContent(holidays:holidays.holidays,
                                                  entries:[try civil(2026,12,21):[SheetEntry("Büro bis 13 Uhr")],
                                                           try civil(2026,12,24):[SheetEntry("Bescherung",time:"18:00")]]))
            try emit5("week-strip-sunday-us",try SheetDayWeek(weekContaining:try civil(2027,7,4),
                                                               bridge:CalendarBridge(localeIdentifier:"en_US",displayFirstWeekday:.sunday)),
                      .weekStrip,width:.fixed(720),height:.content,
                      content:DayWeekSheetContent(holidays:[try civil(2027,7,4):["Independence Day"]],emphasizedWeekdays:[.sunday,.saturday]),
                      theme:.modernist)
            let w51 = try SheetDayWeek(weekContaining:try civil(2026,12,16),bridge:de)
            let plans = DayWeekSheetContent(entries:[try civil(2026,12,14):[SheetEntry("Zahnarzt",time:"9:30")],
                                                     try civil(2026,12,16):[SheetEntry("Abgabe Bericht")],
                                                     try civil(2026,12,17):[SheetEntry("Elternabend",time:"19:00"),SheetEntry("Geschenke kaufen")],
                                                     try civil(2026,12,19):[SheetEntry("Weihnachtsmarkt",time:"16:00")]])
            try emit5("week-grid-1200-screen",w51,.weekGrid,width:.fixed(1200),height:.fixed(560),content:plans)
            try emit5("week-grid-band-screen",w51,DayWeekSheetPreset.weekGrid.decorated(band(5)),width:.fixed(1200),height:.fixed(760),
                      content:plans,artwork:art("botanical-watercolor",12))
            try emit5("week-grid-a5-print",w51,.weekGrid,medium:.print(viewingDistance:0.5),width:.fixed(595.28),height:.fixed(419.53),
                      content:plans,pdf:true)
            try emit5("week-grid-a4-print-band-jan",try SheetDayWeek(weekContaining:try civil(2027,1,13),bridge:de),
                      DayWeekSheetPreset.weekGrid.decorated(band(5)),medium:.print(viewingDistance:0.5),
                      width:.fixed(841.89),height:.fixed(595.28),
                      content:DayWeekSheetContent(entries:[try civil(2027,1,11):[SheetEntry("Jahresplanung",time:"10:00")],
                                                           try civil(2027,1,15):[SheetEntry("Skiwochenende packen")]]),
                      artwork:art("alpine-reverie",1),pdf:true)
            // The turn of the year: 28 December to 3 January belongs to December by its Thursday.
            try emit5("week-grid-turn-of-year",try SheetDayWeek(weekContaining:try civil(2026,12,30),bridge:de),
                      DayWeekSheetPreset.weekGrid.decorated(band(5)),width:.fixed(1200),height:.fixed(760),
                      content:DayWeekSheetContent(holidays:[try civil(2027,1,1):["Neujahr"]]),theme:.midnight,
                      artwork:art("polar-lights",12))
            try emit5("week-grid-chain-200",w51,.weekGrid,width:.fixed(200),height:.fixed(640),content:plans,chain:true)
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted,.sortedKeys,.withoutEscapingSlashes]
        try encoder.encode(Manifest(revision:"TG10-step5",entries:entries,years:yearEntries)).write(to:directory.appendingPathComponent("manifest.json"),options:.atomic)
        print("SHEET_SPECIMENS=\(entries.count) YEAR_SPECIMENS=\(yearEntries.count)")
    }
    #endif
}
