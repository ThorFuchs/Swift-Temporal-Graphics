import TemporalFoundation

/// Advance widths per unit of cap height, measured once with the provider.
/// Widths scale linearly with the size, so the solver works on numbers only.
struct SheetTypeMetrics: Sendable {
    /// Cap height per em of each face, keyed by face ID.
    let capPerEm: [String: Double]
    let faces: SheetTypefaces
    let widestDay: Double
    let weekday: [WeekdaySymbolForm: Double]
    let weekColumn: Double
    let title: Double, titleAbbreviated: Double
    /// Legend entries, advance per pt of cap height.
    let legend: [Double]
    /// Widest folio line, advance per pt of cap height (0 = none).
    let folio: Double
    let titleNameLead: Double, titleAbbreviatedLead: Double
    /// Month name and year alone (title over artwork: two lines).
    let nameOnly: Double, nameAbbreviatedOnly: Double, yearOnly: Double

    static let reference = 100.0

    init(month: SheetMonth,preset: SheetPreset,faces: SheetTypefaces,measurer: any SheetTextMeasurer) throws {
        var caps: [String: Double] = [:]
        for face in faces.all {
            let c = try measurer.capHeightPerEm(fontFamily:face)
            guard c.isFinite, c > 0.2, c < 1.5 else { throw GraphicsError.invalidText }
            caps[face] = c
        }
        let r = Self.reference
        /// Advance of `s` in `face` per pt of cap height.
        func width(_ s: String,_ face: String) throws -> Double {
            let m = try measurer.measure(s,style:TextStyle(fontFamily:face,size:r,color:"#000000"))
            guard m.width.isFinite, m.width > 0 else { throw GraphicsError.invalidText }
            return m.width/r/caps[face]!
        }
        capPerEm = caps
        self.faces = faces
        widestDay = try (1...31).map { try width(String($0),faces.day) }.max()!
        var wd: [WeekdaySymbolForm: Double] = [:]
        for (form,labels) in month.weekdayLabels {
            let face = form == .wide ? faces.weekdayWide : faces.weekday
            wd[form] = try labels.map { try width($0,face) }.max()!
        }
        weekday = wd
        weekColumn = preset.showsWeekNumbers
            ? try max(width("53",faces.weekNumber),width(month.weekNumberHeading,faces.weekHeading)) : 0
        func measureTitle(_ name: String) throws -> (Double,Double) {
            guard preset.titleShowsYear else { return (try width(name,faces.title),0) }
            let lead = try width(name+" ",faces.title)
            return (lead+(try width(month.year,faces.titleYear)),lead)
        }
        (title,titleNameLead) = try measureTitle(month.monthName)
        (titleAbbreviated,titleAbbreviatedLead) = try measureTitle(month.monthAbbreviation)
        guard preset.folioTexts.allSatisfy({ !$0.isEmpty && $0.count <= 80 && !$0.contains("\n") }) else { throw GraphicsError.invalidText }
        folio = try preset.folioTexts.map { try width($0,faces.weekNumber) }.max() ?? 0
        nameOnly = try width(month.monthName,faces.title)
        nameAbbreviatedOnly = try width(month.monthAbbreviation,faces.title)
        yearOnly = try width(month.year,faces.titleYear)
        legend = try preset.legendEntries.map { entry in
            guard !entry.isEmpty, entry.count <= 120 else { throw GraphicsError.invalidText }
            return try width(entry,faces.weekNumber)
        }
    }

    /// Font size that gives `face` the cap height `cap`.
    func size(_ face: String,cap: Double) -> Double { cap/capPerEm[face]! }
}

/// Compression state: t1 spacing, t2 cell padding, stage-3 reserved areas.
struct SheetCompression: Equatable {
    var t1 = 0.0, t2 = 0.0
    var reserved: [SheetReservedArea] = []
    var stage = 0
    /// Year views: every tile abbreviates once one tile has to (§7.2).
    var abbreviatesTitle = false
}

/// Placed geometry of a month sheet. All values in pt, origin top left.
public struct MonthSheetGeometry: Equatable, Sendable {
    public struct Title: Equatable, Sendable {
        public let x, baseline, capHeight, fontSize, yearFontSize, width, yearOffset: Double
        public let abbreviated: Bool
        /// Title over the band artwork: name and year on two centred lines.
        public var overlay: Overlay? = nil
    }
    public struct Overlay: Equatable, Sendable {
        /// The calm area of the artwork in sheet coordinates.
        public let area: Rect
        public let nameX, nameBaseline, nameFontSize, yearX, yearBaseline, yearFontSize, capHeight: Double
        public let ink: String
    }
    public struct Labels: Equatable, Sendable {
        public let top, baseline, capHeight, fontSize, headingFontSize: Double
        public let form: WeekdaySymbolForm
    }
    public struct WeekColumn: Equatable, Sendable {
        public let x, width, capHeight, fontSize: Double
    }
    /// A slot for month artwork (band or side image), width : height = ratio.
    public struct ImageZone: Equatable, Sendable {
        public enum Kind: String, Sendable { case band, side }
        public let kind: Kind
        public let rect: Rect
        public let ratio: Double
        public let density: SheetImageDensity
    }
    public struct Frame: Equatable, Sendable {
        /// Outer edge of the frame.
        public let rect: Rect
        public let style: SheetDecoration.Frame.Style
        /// Rule or band width in pt.
        public let width: Double
        /// Corner zone edge q in pt; each corner centre sits on the frame centre line.
        public let cornerSize: Double
        public let corners: [SheetCorner]
        public func centre(of corner: SheetCorner) -> Point {
            Point(x:corner.isLeft ? rect.x+width/2 : rect.x+rect.width-width/2,
                  y:corner.isTop ? rect.y+width/2 : rect.y+rect.height-width/2)
        }
    }
    public let size: Size
    public let u: Double
    public let faces: SheetTypefaces
    public let dayFontSize: Double
    public let padding: Double
    public let margins: (left: Double, top: Double, right: Double, bottom: Double)
    public let title: Title
    public let weekdays: Labels?
    public let weekColumn: WeekColumn?
    public let gridX, gridY, cellWidth, cellHeight, gapX, gapY: Double
    public let referenceRows, drawnRows: Int
    /// Free zone below the drawn rows (natural6, v-align top): notes or image.
    public let freeBelowGrid: Double
    public let band: ImageZone?
    public let side: ImageZone?
    /// Marker strip beside the block, from block top to the reference grid bottom.
    public let marker: Rect?
    public let frame: Frame?
    /// Title centred between two top corner zones.
    public let titleCentred: Bool
    /// Lines for holiday names below the reference grid, block-wide.
    public struct Legend: Equatable, Sendable {
        public let x, top, width, capHeight, fontSize, lineHeight: Double
        public let lines: Int
    }
    public let legend: Legend?
    /// Cell height reserved below the day number for marks.
    public let markReserve: Double
    /// Folio entry lines below the number (and marks), or nil without entries.
    public struct Folio: Equatable, Sendable {
        /// First baseline below the cell top; further lines follow at `lineHeight`.
        public let firstBaseline, capHeight, fontSize, lineHeight: Double
        public let lines: Int
    }
    public var folio: Folio? = nil

    public func cell(row: Int,column: Int) -> Rect {
        Rect(x:gridX+Double(column)*(cellWidth+gapX),y:gridY+Double(row)*(cellHeight+gapY),
             width:cellWidth,height:cellHeight)
    }
    public var cellRatio: Double { cellWidth/cellHeight }

    public static func == (a: Self,b: Self) -> Bool {
        a.size == b.size && a.u == b.u && a.title == b.title && a.weekdays == b.weekdays
            && a.weekColumn == b.weekColumn && a.gridX == b.gridX && a.gridY == b.gridY
            && a.cellWidth == b.cellWidth && a.cellHeight == b.cellHeight
            && a.gapX == b.gapX && a.gapY == b.gapY && a.drawnRows == b.drawnRows
            && a.margins == b.margins && a.band == b.band && a.side == b.side
            && a.marker == b.marker && a.frame == b.frame
    }
}

extension MonthSheetGeometry {
    /// The same placement moved down by `dy` (vertical alignment).
    func shifted(_ dy: Double) -> MonthSheetGeometry {
        func r(_ x: Rect) -> Rect { Rect(x:x.x,y:x.y+dy,width:x.width,height:x.height) }
        func zone(_ z: ImageZone?) -> ImageZone? { z.map { ImageZone(kind:$0.kind,rect:r($0.rect),ratio:$0.ratio,density:$0.density) } }
        let t = title
        return MonthSheetGeometry(
            size:size,u:u,faces:faces,dayFontSize:dayFontSize,padding:padding,
            margins:(margins.left,margins.top+dy,margins.right,margins.bottom-dy),
            title:Title(x:t.x,baseline:t.baseline+dy,capHeight:t.capHeight,fontSize:t.fontSize,yearFontSize:t.yearFontSize,
                        width:t.width,yearOffset:t.yearOffset,abbreviated:t.abbreviated,
                        overlay:t.overlay.map { o in Overlay(area:r(o.area),nameX:o.nameX,nameBaseline:o.nameBaseline+dy,
                            nameFontSize:o.nameFontSize,yearX:o.yearX,yearBaseline:o.yearBaseline+dy,yearFontSize:o.yearFontSize,
                            capHeight:o.capHeight,ink:o.ink) }),
            weekdays:weekdays.map { Labels(top:$0.top+dy,baseline:$0.baseline+dy,capHeight:$0.capHeight,fontSize:$0.fontSize,
                                           headingFontSize:$0.headingFontSize,form:$0.form) },
            weekColumn:weekColumn,gridX:gridX,gridY:gridY+dy,cellWidth:cellWidth,cellHeight:cellHeight,gapX:gapX,gapY:gapY,
            referenceRows:referenceRows,drawnRows:drawnRows,freeBelowGrid:freeBelowGrid-dy,
            band:zone(band),side:zone(side),marker:marker.map(r),
            frame:frame.map { Frame(rect:r($0.rect),style:$0.style,width:$0.width,cornerSize:$0.cornerSize,corners:$0.corners) },
            titleCentred:titleCentred,
            legend:legend.map { Legend(x:$0.x,top:$0.top+dy,width:$0.width,capHeight:$0.capHeight,fontSize:$0.fontSize,
                                       lineHeight:$0.lineHeight,lines:$0.lines) },
            markReserve:markReserve,folio:folio)
    }
}

/// Demand of one month at base unit u in a sheet W × H (§3.1–3.2).
struct SheetDemand {
    var fits: Bool
    var fitsWidth, fitsHeight, fitsTitle: Bool
    var cellWidthAvailable, cellHeightAvailable, cellWidthNeed, cellHeightNeed: Double
    var titleWidth, titleAvailable: Double
    var rows: Int
    var margin, gapX, gapY, titleGap, padding, titleCap: Double
    var weekdayForm: WeekdaySymbolForm?
    var weekdayCap, weekdayBand, weekColumn, weekGap, weekCap: Double
    var abbreviated: Bool
    // Decoration (§9): frame inset, corner reserves, image zones.
    var frameWidth, inset, cornerSize, bottomExtra: Double
    var titleInsetLeft, titleInsetRight: Double
    var contentWidth, contentHeight: Double
    var bandRatio: Double?
    var imageGap, sideWidth, sideHeight, sideGap, markerWidth, markerGap: Double
    var fitsBand: Bool
    // Holiday legend below the grid.
    var legendCap = 0.0, legendGap = 0.0, legendLineHeight = 0.0
    var legendHeight: Double { legendGap+legendLineHeight*Double(legendLines) }
    var legendLines = 0
    /// Title over the band artwork: cap height in pt, or nil when it keeps its row.
    var overlayCap: Double?
    var overlayAbbreviated = false
    var folioCap = 0.0
}

struct MonthSheetSolver {
    let preset: SheetPreset
    let legibility: SheetLegibility
    let metrics: SheetTypeMetrics
    let month: SheetMonth
    let size: Size
    /// Largest band share of the inner height on this medium (print: 0.42).
    let bandShareCap: Double
    /// Title over the band artwork: required, off, or wherever it fits.
    enum Overlay { case auto, required, off }
    var overlay = Overlay.auto

    var referenceRows: Int { preset.rows == .fill ? month.rows : 6 }

    /// Stage-3 sub-steps that apply to this preset, in order.
    var stage3Areas: [SheetReservedArea] {
        SheetReservedArea.allCases.filter { $0 != .dayNumber && ($0 != .decoration || preset.decoration.isCompressible) }
    }

    func demand(u: Double,_ c: SheetCompression) -> SheetDemand {
        let p = preset, m = metrics
        let rows = referenceRows
        let titleCap = (c.reserved.contains(.title) ? p.titleCap.minimum : p.titleCap.ideal)*u
        var margin = max(p.margin.at(c.t1)*u,p.marginFloor)
        let gx = p.gapX.at(c.t1)*u, gy = p.gapY.at(c.t1)*u
        let aT = p.titleGap.at(c.t1)*u
        let pad = p.padding.at(c.t2)*u
        let kw = p.cellWidth.at(c.t2), kh = p.cellHeight.at(c.t2)
        let deco = p.decoration, compress = c.reserved.contains(.decoration)
        // Frame: rule or painted border, inner clearance, corner zones (§9.4).
        var frameWidth = 0.0, inset = 0.0, q = 0.0, bottomExtra = 0.0
        var titleInsetLeft = 0.0, titleInsetRight = 0.0
        if let fr = deco.frame {
            frameWidth = fr.style == .line ? max(fr.lineWidth*u,fr.lineFloor) : fr.bandWidth*u
            inset = frameWidth+fr.clearance*u
            q = fr.cornerSize*u
            if !fr.corners.isEmpty {
                let reach = fr.growsIn ? q/2 : q
                margin = max(margin,(fr.growsIn ? q/2 : 0)+0.4*u)
                if fr.corners.contains(where:{ !$0.isTop }) { bottomExtra = max(0,reach+0.3*u-inset) }
                // The title zone ends before a top corner (clear 0.6 u), unless a top band takes the first line.
                let r = max(0,reach+fr.titleClearance*u-fr.clearance*u)
                let titleOnTop = deco.band?.anchor != .top
                if titleOnTop {
                    if fr.centresTitle { titleInsetLeft = r; titleInsetRight = r }
                    else if fr.corners.contains(.topRight) { titleInsetRight = r }
                    else if fr.corners.contains(.topLeft) { titleInsetLeft = r }
                }
            }
        }
        let W = size.width-2*margin-2*inset, H = size.height-2*margin-2*inset-bottomExtra
        let aB = deco.imageGap.at(c.t1)*u
        // Band: ratio 3:1 → 4:1 → 5:1 → 7:1 in stage 3c until its share fits.
        var bandRatio: Double?, bandHeight = 0.0, fitsBand = true
        if let band = deco.band {
            let share = min(band.maxShare,bandShareCap)
            var r = band.ratio
            if compress {
                for candidate in band.ratios where candidate >= band.ratio {
                    r = candidate
                    if W/candidate <= share*H*0.85 { break }
                }
            }
            bandRatio = r; bandHeight = W/r
            if !compress { fitsBand = bandHeight <= share*H+1e-6 }
        }
        let bandTop = deco.band?.anchor == .top ? bandHeight+aB : 0
        let bandBetween = deco.band?.anchor == .between ? bandHeight+aB : 0
        var sideWidth = 0.0, sideHeight = 0.0, sideGap = 0.0
        if let side = deco.side {
            let share = compress ? side.minShare : side.maxShare
            sideWidth = min((H-bandTop)*side.ratio,share*W)
            sideHeight = sideWidth/side.ratio
            sideGap = side.gap*u
        }
        let markerWidth = (deco.marker?.width ?? 0)*u, markerGap = (deco.marker?.gap ?? 0)*u

        let weekdayCap = max(p.weekdayCap*u,legibility.weekdayFloor)
        let weekdayBand = p.showsWeekdays ? weekdayCap+2*p.weekdayPadding*u+p.weekdayGap*u : 0
        let weekCap = max(p.weekNumberCap*u,legibility.weekNumberFloor)
        let weekColumn = p.showsWeekNumbers ? m.weekColumn*weekCap : 0
        let weekGap = p.showsWeekNumbers ? p.weekNumberGap*u : 0

        let horizontal = weekColumn+weekGap+6*gx+sideWidth+sideGap+markerWidth+markerGap
        let wcAv = (W-horizontal)/7

        // Folio entries: below number and marks, cap 0.62 u (floor as the week numbers), pitch 1.5 cap.
        let folioCap = p.folioLines > 0 ? max(0.62*u,legibility.weekNumberFloor) : 0
        let folioBlock = p.folioLines > 0 ? 0.45*u+Double(p.folioLines)*1.5*folioCap : 0
        var wcNeed = max(kw*u,m.widestDay*u+2*pad,m.folio*folioCap+2*pad)
        let hcNeed = max(kh*u+p.markReserve*u,u+2*pad+p.markReserve*u+folioBlock)
        var form: WeekdaySymbolForm?
        if p.showsWeekdays, !p.weekdayForms.isEmpty {
            let forms = c.reserved.contains(.weekdays) ? p.weekdayForms : [p.weekdayForms[0]]
            for f in forms {
                let w = (m.weekday[f] ?? .infinity)*weekdayCap
                if w+0.3*u <= max(wcAv,wcNeed) || f == forms.last {
                    form = f; wcNeed = max(wcNeed,w+0.3*u); break
                }
            }
        }
        // Legend: wrapped at the narrowest block the placement can produce (cells at their need).
        let legendCap = max(p.weekdayCap*u,legibility.weekdayFloor)
        let legendLineHeight = 1.75*legendCap
        var legendLines = 0, fitsLegend = true
        if !m.legend.isEmpty {
            let width = 7*wcNeed+6*gx+weekColumn+weekGap, gap = 1.6*legendCap
            var used = 0.0
            legendLines = 1
            for entry in m.legend.map({ $0*legendCap }) {
                if entry > width { fitsLegend = false }
                if used > 0, used+gap+entry > width { legendLines += 1; used = 0 }
                used += (used > 0 ? gap : 0)+entry
            }
        }
        let legendGap = legendLines > 0 ? 1.0*u : 0
        let legendHeight = legendGap+legendLineHeight*Double(legendLines)
        // Title over the artwork (opt-in): two centred lines in the calm area, at most the
        // ideal title size, at least the minimum; the title row is then free.
        var overlayCap: Double?, overlayAbbreviated = false
        if overlay != .off, let band = deco.band, band.anchor == .top, let area = band.titleArea, let r = bandRatio,
           let zone = area.zoneRect(ratio:r) {
            let safeW = zone.width*W, safeH = zone.height*(W/r)
            // The full name first; the abbreviation only once stage 3b admits it.
            let year = p.titleShowsYear ? m.yearOnly*0.55 : 0, lines = p.titleShowsYear ? 2.05 : 1.0
            for (name,abbreviated) in [(m.nameOnly,false),(m.nameAbbreviatedOnly,true)]
            where !abbreviated || c.reserved.contains(.title) {
                let cap = min(p.titleCap.ideal*u,0.92*safeW/max(name,year),0.9*safeH/lines)
                if cap >= p.titleCap.minimum*u-1e-9 { overlayCap = cap; overlayAbbreviated = abbreviated; break }
            }
        }
        let titleRow = overlayCap == nil ? titleCap+aT : 0
        let vertical = bandTop+titleRow+bandBetween+weekdayBand+Double(rows-1)*gy+legendHeight
        let hcAv = (H-vertical)/Double(rows)
        let titleAvailable = 7*wcAv+6*gx+weekColumn+weekGap-titleInsetLeft-titleInsetRight
        var titleWidth = m.title*titleCap, abbreviated = false
        if c.abbreviatesTitle || (titleWidth > titleAvailable && c.reserved.contains(.title)) {
            abbreviated = true; titleWidth = m.titleAbbreviated*titleCap
        }
        let fw = wcAv >= wcNeed-1e-9, fh = hcAv >= hcNeed-1e-9
        let ft = overlay == .required ? overlayCap != nil : overlayCap != nil || titleWidth <= titleAvailable+1e-9
        var result = SheetDemand(fits:fw && fh && ft && fitsBand && fitsLegend && W > 0 && H > 0,fitsWidth:fw,fitsHeight:fh,fitsTitle:ft,
                           cellWidthAvailable:wcAv,cellHeightAvailable:hcAv,cellWidthNeed:wcNeed,cellHeightNeed:hcNeed,
                           titleWidth:titleWidth,titleAvailable:titleAvailable,rows:rows,margin:margin,
                           gapX:gx,gapY:gy,titleGap:aT,padding:pad,titleCap:titleCap,weekdayForm:form,
                           weekdayCap:weekdayCap,weekdayBand:weekdayBand,weekColumn:weekColumn,weekGap:weekGap,
                           weekCap:weekCap,abbreviated:abbreviated,
                           frameWidth:frameWidth,inset:inset,cornerSize:q,bottomExtra:bottomExtra,
                           titleInsetLeft:titleInsetLeft,titleInsetRight:titleInsetRight,
                           contentWidth:W,contentHeight:H,bandRatio:bandRatio,imageGap:aB,
                           sideWidth:sideWidth,sideHeight:sideHeight,sideGap:sideGap,
                           markerWidth:markerWidth,markerGap:markerGap,fitsBand:fitsBand)
        result.legendCap = legendCap; result.legendGap = legendGap
        result.legendLineHeight = legendLineHeight; result.legendLines = legendLines
        result.overlayCap = overlayCap; result.overlayAbbreviated = overlayAbbreviated
        result.folioCap = folioCap
        return result
    }

    /// Largest u that satisfies every condition (bisection; demand grows with u).
    func uStar(_ c: SheetCompression,ceiling: Double? = nil) -> Double {
        var lo = 0.2, hi = (ceiling ?? legibility.uMax)*1.0001
        // Floors (legibility minimum of labels and legend) can keep the
        // smallest u from fitting: then find the first u that fits on a grid.
        if !demand(u:lo,c).fits {
            guard let first = (1...64).lazy.map({ lo+(hi-lo)*Double($0)/64 }).first(where:{ demand(u:$0,c).fits })
            else { return 0 }
            lo = first
        }
        if demand(u:hi,c).fits { return hi }
        for _ in 0..<48 {
            let mid = (lo+hi)/2
            if demand(u:mid,c).fits { lo = mid } else { hi = mid }
        }
        return lo
    }

    /// Smallest t in 0…1 for which `make(t)` still reaches u_ideal.
    private func relax(_ make: (Double) -> SheetCompression) -> SheetCompression {
        let target = legibility.uIdeal
        var lo = 0.0, hi = 1.0
        for _ in 0..<24 {
            let mid = (lo+hi)/2
            if uStar(make(mid),ceiling:target) >= target { hi = mid } else { lo = mid }
        }
        return make(hi)
    }

    func solve(fitting: SheetFitting) throws -> (MonthSheetGeometry,SheetLayoutReport) {
        // Title over the artwork (opt-in): taken when it costs no compensation stage
        // against the title in its row; otherwise the row title stands.
        guard overlay == .auto, preset.decoration.band?.titleArea != nil, preset.decoration.band?.anchor == .top
        else { return try solveOnce(fitting:fitting) }
        var plain = self, over = self
        plain.overlay = .off; over.overlay = .required
        let row: (MonthSheetGeometry,SheetLayoutReport)
        do { row = try plain.solveOnce(fitting:fitting) }
        catch {
            if let art = try? over.solveOnce(fitting:fitting) { return art }
            throw error
        }
        guard let art = try? over.solveOnce(fitting:fitting), art.1.stage <= row.1.stage,
              art.0.u >= min(row.0.u,legibility.uIdeal)-1e-6
        else { return row }
        return art
    }

    func solveOnce(fitting: SheetFitting) throws -> (MonthSheetGeometry,SheetLayoutReport) {
        guard [size.width,size.height].allSatisfy({ $0.isFinite && $0 > 0 && $0 <= 100_000 })
        else { throw SheetLayoutError.invalidRequest }
        let ideal = legibility.uIdeal, maxStage = fitting.maxStage
        var trace: [SheetLayoutReport.Step] = []
        let zero = SheetCompression()
        let u0 = uStar(zero)
        trace.append(.init(stage:"0",uStar:u0))
        if u0 >= ideal {
            let u = min(u0,legibility.uMax)
            return finish(u:u,zero,status:u0 >= legibility.uMax ? .surplus : .ok,uStar:u0,trace:trace)
        }
        // Stages 1 and 2: continuous, only as far as u_ideal needs.
        let continuous: [(Int,(Double) -> SheetCompression)] = [
            (1,{ SheetCompression(t1:$0,stage:1) }),
            (2,{ SheetCompression(t1:1,t2:$0,stage:2) })]
        for (stage,make) in continuous {
            guard stage <= maxStage else { try refuse(needed:stage,uStar:u0,trace:trace) }
            let full = uStar(make(1))
            trace.append(.init(stage:String(stage),uStar:full))
            if full >= ideal { return finish(u:ideal,relax(make),status:.ok,uStar:full,trace:trace) }
        }
        // Stage 3: reserved areas, cumulative; spacing is given back afterwards.
        guard maxStage >= 3 else { try refuse(needed:3,uStar:u0,trace:trace) }
        var reserved: [SheetReservedArea] = []
        var last = 0.0
        for area in stage3Areas {
            reserved.append(area)
            let r = reserved
            last = uStar(SheetCompression(t1:1,t2:1,reserved:r,stage:3))
            trace.append(.init(stage:"3:"+r.map(\.rawValue).joined(separator:"+"),uStar:last))
            if last >= ideal {
                return finish(u:ideal,relax({ SheetCompression(t1:$0,t2:$0,reserved:r,stage:3) }),status:.ok,uStar:last,trace:trace)
            }
        }
        // Stage 4: all roles proportionally below u_ideal, not below u_min.
        guard maxStage >= 4 else { try refuse(needed:4,uStar:last,trace:trace) }
        guard last >= legibility.uMin else { try refuse(needed:5,uStar:last,trace:trace) }
        return finish(u:last,SheetCompression(t1:1,t2:1,reserved:reserved,stage:4),status:.reduced,uStar:last,trace:trace)
    }

    /// Compression after every admitted stage up to `stage` is fully applied.
    private func exhausted(_ stage: Int) -> SheetCompression {
        switch stage {
        case ...0: SheetCompression()
        case 1: SheetCompression(t1:1,stage:1)
        case 2: SheetCompression(t1:1,t2:1,stage:2)
        default: SheetCompression(t1:1,t2:1,reserved:stage3Areas,stage:min(stage,4))
        }
    }

    /// Refusal report. `needed` is the first stage the policy does not admit
    /// (5 = preset change). The deficit is measured at u_ideal after every
    /// admitted stage, or at u_min when even stage 4 is exhausted.
    private func refuse(needed: Int,uStar: Double,trace: [SheetLayoutReport.Step]) throws -> Never {
        let c = exhausted(needed-1)
        let d = demand(u:needed == 5 ? legibility.uMin : legibility.uIdeal,c)
        var deficit: [SheetBinding: Double] = [:]
        if !d.fitsWidth { deficit[.width] = (d.cellWidthNeed-d.cellWidthAvailable)*7 }
        if !d.fitsHeight { deficit[.height] = (d.cellHeightNeed-d.cellHeightAvailable)*Double(d.rows) }
        if !d.fitsTitle { deficit[.title] = d.titleWidth-d.titleAvailable }
        if !d.fitsBand, let r = d.bandRatio, let band = preset.decoration.band {
            deficit[.height] = max(deficit[.height] ?? 0,d.contentWidth/r-min(band.maxShare,bandShareCap)*d.contentHeight)
        }
        let binding = deficit.max { $0.value < $1.value }?.key
        throw SheetLayoutError.doesNotFit(SheetLayoutReport(
            status:.bottleneck,stage:needed,reserved:c.reserved,u:0,uStar:uStar,trace:trace,
            binding:binding,deficit:deficit,suggestion:needed == 5 ? preset.fallback : nil,
            weekdayForm:d.weekdayForm,titleAbbreviated:d.abbreviated))
    }

    /// Placement with distribution of the remaining area (§3.5):
    /// cells up to k_max·u within the ratio band, then gaps, then margins.
    func finish(u: Double,_ c: SheetCompression,status: SheetStatus,uStar: Double,
                        trace: [SheetLayoutReport.Step]) -> (MonthSheetGeometry,SheetLayoutReport) {
        let d = demand(u:u,c), p = preset, m = metrics
        let rows = d.rows
        var wc = min(max(d.cellWidthAvailable,d.cellWidthNeed),p.cellWidth.maximum*u)
        var hc = min(max(d.cellHeightAvailable,d.cellHeightNeed),p.cellHeight.maximum*u)
        if wc/hc > p.cellRatio.upperBound { wc = max(p.cellRatio.upperBound*hc,d.cellWidthNeed) }
        if wc/hc < p.cellRatio.lowerBound { hc = max(wc/p.cellRatio.lowerBound,d.cellHeightNeed) }
        var gx = d.gapX, gy = d.gapY
        var restX = max(0,(d.cellWidthAvailable-wc)*7)
        let addX = min(restX/6,max(0,p.gapX.maximum*u-gx))
        gx += addX; restX -= addX*6
        var restY = max(0,(d.cellHeightAvailable-hc)*Double(rows))
        if p.rows == .fill, rows > 1 {
            let addY = min(restY/Double(rows-1),max(0,p.gapY.maximum*u-gy))
            gy += addY; restY -= addY*Double(rows-1)
        }
        let deco = p.decoration
        // The outer box hugs the block horizontally; vertically it keeps the margin (v-align top).
        let left = d.margin+restX/2, top = d.margin
        let outerWidth = size.width-2*left
        let cx = left+d.inset, cw = outerWidth-2*d.inset
        var y = top+d.inset
        var band: MonthSheetGeometry.ImageZone?
        if let b = deco.band, b.anchor == .top, let r = d.bandRatio {
            band = .init(kind:.band,rect:Rect(x:cx,y:y,width:cw,height:cw/r),ratio:r,density:b.density)
            y += cw/r+d.imageGap
        }
        let blockTop = y
        let blockWidth = d.weekColumn+d.weekGap+7*wc+6*gx
        var bx = cx
        var side: MonthSheetGeometry.ImageZone?
        if let sd = deco.side, sd.edge == .left {
            side = .init(kind:.side,rect:Rect(x:bx,y:y,width:d.sideWidth,height:d.sideHeight),ratio:sd.ratio,density:sd.density)
            bx += d.sideWidth+d.sideGap
        }
        var markerX: Double?
        if let mk = deco.marker, mk.edge == .left { markerX = bx; bx += d.markerWidth+d.markerGap }
        if let mk = deco.marker, mk.edge == .right { markerX = bx+blockWidth+d.markerGap }
        if let sd = deco.side, sd.edge == .right {
            side = .init(kind:.side,rect:Rect(x:cx+cw-d.sideWidth,y:y,width:d.sideWidth,height:d.sideHeight),
                         ratio:sd.ratio,density:sd.density)
        }
        let x0 = bx
        let centred = deco.frame?.centresTitle == true && d.titleInsetLeft > 0
        let titleX = centred ? x0+d.titleInsetLeft+(blockWidth-d.titleInsetLeft-d.titleInsetRight-d.titleWidth)/2
                             : x0+d.titleInsetLeft
        var title = MonthSheetGeometry.Title(
            x:titleX,baseline:y+d.titleCap,capHeight:d.titleCap,fontSize:m.size(m.faces.title,cap:d.titleCap),
            yearFontSize:m.size(m.faces.titleYear,cap:d.titleCap),width:d.titleWidth,
            yearOffset:(d.abbreviated ? m.titleAbbreviatedLead : m.titleNameLead)*d.titleCap,abbreviated:d.abbreviated)
        if let planned = d.overlayCap, let zone = band, let area = deco.band?.titleArea, let unit = area.zoneRect(ratio:zone.ratio) {
            // Name over year, both centred in the calm area; the year at 0.55 of the cap.
            let rect = Rect(x:zone.rect.x+unit.x*zone.rect.width,y:zone.rect.y+unit.y*zone.rect.height,
                            width:unit.width*zone.rect.width,height:unit.height*zone.rect.height)
            let abbreviated = d.overlayAbbreviated
            let name = abbreviated ? m.nameAbbreviatedOnly : m.nameOnly
            // The band hugs the block, so it can be a little narrower than planned.
            let year = p.titleShowsYear ? m.yearOnly*0.55 : 0, lines = p.titleShowsYear ? 2.05 : 1.0
            let cap = min(planned,0.92*rect.width/max(name,year),0.9*rect.height/lines)
            let nameWidth = name*cap, yearCap = 0.55*cap
            let yearWidth = m.yearOnly*yearCap
            let top = rect.y+(rect.height-lines*cap)/2
            title = MonthSheetGeometry.Title(
                x:rect.x+(rect.width-nameWidth)/2,baseline:top+cap,capHeight:cap,fontSize:m.size(m.faces.title,cap:cap),
                yearFontSize:m.size(m.faces.titleYear,cap:yearCap),width:nameWidth,yearOffset:0,abbreviated:abbreviated,
                overlay:.init(area:rect,nameX:rect.x+(rect.width-nameWidth)/2,nameBaseline:top+cap,
                              nameFontSize:m.size(m.faces.title,cap:cap),yearX:rect.x+(rect.width-yearWidth)/2,
                              yearBaseline:top+2.05*cap,yearFontSize:m.size(m.faces.titleYear,cap:yearCap),capHeight:cap,
                              ink:area.safeArea.ink))
        } else {
            y += d.titleCap+d.titleGap
        }
        if let b = deco.band, b.anchor == .between, let r = d.bandRatio {
            band = .init(kind:.band,rect:Rect(x:x0,y:y,width:blockWidth,height:blockWidth/r),ratio:r,density:b.density)
            y += blockWidth/r+d.imageGap
        }
        var weekdays: MonthSheetGeometry.Labels?
        if p.showsWeekdays, let form = d.weekdayForm {
            weekdays = .init(top:y,baseline:y+p.weekdayPadding*u+d.weekdayCap,capHeight:d.weekdayCap,
                             fontSize:m.size(form == .wide ? m.faces.weekdayWide : m.faces.weekday,cap:d.weekdayCap),
                             headingFontSize:m.size(m.faces.weekHeading,cap:d.weekCap),form:form)
            y += d.weekdayBand
        }
        let week: MonthSheetGeometry.WeekColumn? = p.showsWeekNumbers
            ? .init(x:x0,width:d.weekColumn,capHeight:d.weekCap,fontSize:m.size(m.faces.weekNumber,cap:d.weekCap)) : nil
        let drawn = p.rows == .fixed6 ? 6 : month.rows
        let reference = Double(rows)*hc+Double(rows-1)*gy
        let used = Double(drawn)*hc+Double(drawn-1)*gy
        // The frame hugs the block on all sides (draft E1); remaining height stays below it.
        let legend: MonthSheetGeometry.Legend? = d.legendLines > 0 ? .init(
            x:x0,top:y+reference+d.legendGap,width:blockWidth,capHeight:d.legendCap,
            fontSize:m.size(m.faces.weekNumber,cap:d.legendCap),lineHeight:d.legendLineHeight,lines:d.legendLines) : nil
        let blockBottom = y+reference+d.legendHeight
        let frame: MonthSheetGeometry.Frame? = deco.frame.map { fr in
            .init(rect:Rect(x:left,y:top,width:outerWidth,height:blockBottom+d.inset+d.bottomExtra-top),
                  style:fr.style,width:d.frameWidth,cornerSize:d.cornerSize,corners:fr.corners.sorted())
        }
        let marker = markerX.map { Rect(x:$0,y:blockTop,width:d.markerWidth,height:y+reference-blockTop) }
        let geometry = MonthSheetGeometry(
            size:size,u:u,faces:m.faces,dayFontSize:m.size(m.faces.day,cap:u),padding:d.padding,
            margins:(left,top,left,size.height-blockBottom-d.inset-d.bottomExtra),
            title:title,weekdays:weekdays,weekColumn:week,
            gridX:x0+d.weekColumn+d.weekGap,gridY:y,cellWidth:wc,cellHeight:hc,gapX:gx,gapY:gy,
            referenceRows:rows,drawnRows:drawn,
            freeBelowGrid:size.height-y-used-d.legendHeight-top-d.inset-d.bottomExtra,
            band:band,side:side,marker:marker,frame:frame,titleCentred:centred,legend:legend,
            markReserve:p.markReserve*u,
            folio:p.folioLines > 0 ? .init(firstBaseline:d.padding+u+p.markReserve*u+0.45*u+d.folioCap*1.25,
                                           capHeight:d.folioCap,fontSize:m.size(m.faces.weekNumber,cap:d.folioCap),
                                           lineHeight:1.5*d.folioCap,lines:p.folioLines) : nil)
        var report = SheetLayoutReport(status:status,stage:c.stage,reserved:c.reserved,u:u,uStar:uStar,trace:trace,
                                       binding:nil,deficit:[:],suggestion:nil,weekdayForm:d.weekdayForm,
                                       titleAbbreviated:title.abbreviated)
        report.titleInArtwork = title.overlay != nil
        // Vertical alignment (§3.5): the rest below the bottom margin moves above in the preset's share.
        let rest = geometry.margins.bottom-d.margin
        guard p.verticalAlignment != .top, rest > 1e-6 else { return (geometry,report) }
        return (geometry.shifted(rest*p.verticalAlignment.share),report)
    }
}

/// Solve a month sheet: largest u in the medium's band, compensation only as
/// far as the fitting policy admits, and a report for every outcome.
public struct MonthSheetLayout: Sendable {
    public let geometry: MonthSheetGeometry
    public let report: SheetLayoutReport
    public let month: SheetMonth
    public let preset: SheetPreset

    public init(month: SheetMonth,preset: SheetPreset,medium: SheetMedium,size: Size,
                fitting: SheetFitting = .standard,faces: SheetTypefaces? = nil,measurer: any SheetTextMeasurer) throws {
        let legibility = try SheetLegibility.of(medium,role:preset.role)
        let metrics = try SheetTypeMetrics(month:month,preset:preset,faces:faces ?? .standard(for:medium),measurer:measurer)
        let print: Bool
        if case .print = medium { print = true } else { print = false }
        let solver = MonthSheetSolver(preset:preset,legibility:legibility,metrics:metrics,month:month,size:size,
                                      bandShareCap:print ? 0.42 : 1)
        (geometry,report) = try solver.solve(fitting:fitting)
        self.month = month; self.preset = preset
    }

    init(geometry: MonthSheetGeometry,report: SheetLayoutReport,month: SheetMonth,preset: SheetPreset) {
        self.geometry = geometry; self.report = report; self.month = month; self.preset = preset
    }
}

/// One axis of a flexible sheet (§3.4).
public enum SheetExtent: Equatable, Sendable {
    case fixed(Double)
    /// The axis may move between minimum and maximum; it starts at the ideal.
    case range(minimum: Double,ideal: Double,maximum: Double)
    /// The axis follows from the other one and the ideal cell ratio.
    case content

    var ideal: Double? {
        switch self { case let .fixed(v): v; case let .range(_,v,_): v; case .content: nil }
    }
    var bounds: ClosedRange<Double>? {
        switch self {
        case let .fixed(v): v...v
        case let .range(lo,_,hi): lo...hi
        case .content: nil
        }
    }
    public var isValid: Bool {
        switch self {
        case let .fixed(v): v.isFinite && v > 0 && v <= 20_000
        case let .range(lo,i,hi): [lo,i,hi].allSatisfy { $0.isFinite && $0 > 0 && $0 <= 20_000 } && lo <= i && i <= hi
        case .content: true
        }
    }
}

extension MonthSheetLayout {
    /// Flexible mode (§3.4). Width only: the height follows from u(W) at the
    /// ideal cell height. Height only: the width follows likewise. Ranges on
    /// both axes start at the ideal; a shortfall grows the binding axis up to
    /// its maximum until u_ideal holds without compensation, then the other
    /// axis; a surplus (u at u_max) shrinks each axis towards its minimum onto
    /// the content. The final size is in `geometry.size`.
    public init(month: SheetMonth,preset: SheetPreset,medium: SheetMedium,width: SheetExtent,height: SheetExtent,
                fitting: SheetFitting = .standard,faces: SheetTypefaces? = nil,measurer: any SheetTextMeasurer) throws {
        guard width.isValid, height.isValid, width != .content || height != .content
        else { throw SheetLayoutError.invalidRequest }
        let legibility = try SheetLegibility.of(medium,role:preset.role)
        let metrics = try SheetTypeMetrics(month:month,preset:preset,faces:faces ?? .standard(for:medium),measurer:measurer)
        let print: Bool
        if case .print = medium { print = true } else { print = false }
        func solver(_ w: Double,_ h: Double) -> MonthSheetSolver {
            MonthSheetSolver(preset:preset,legibility:legibility,metrics:metrics,month:month,size:Size(width:w,height:h),
                             bandShareCap:print ? 0.42 : 1)
        }
        let (w,h) = SheetFlexibleExtent.size(width:width,height:height,uIdeal:legibility.uIdeal,
            attempt:{ try? solver($0,$1).solve(fitting:fitting).1 },
            binding:{ w,h in
                do { _ = try solver(w,h).solve(fitting:.refuse) }
                catch let SheetLayoutError.doesNotFit(r) { return r.binding ?? .width }
                catch {}
                return .width
            })
        (geometry,report) = try solver(w,h).solve(fitting:fitting)
        self.month = month; self.preset = preset
    }
}

/// Flexible extents (§3.4), shared by month, day and week sheets: the size a
/// sheet takes for the given axes, from trial solves. `attempt` solves at a
/// size with the request's fitting (nil on a refusal); `binding` names the
/// axis that binds u at a size under `.refuse`.
enum SheetFlexibleExtent {
    static func size(width: SheetExtent,height: SheetExtent,uIdeal: Double,
                     attempt: @escaping (Double,Double) -> SheetLayoutReport?,
                     binding: (Double,Double) -> SheetBinding) -> (Double,Double) {
        func good(_ r: SheetLayoutReport?) -> Bool { r.map { $0.stage == 0 && $0.u >= uIdeal-1e-6 } ?? false }
        /// Smallest x in lo…hi with pred(x), given pred(hi) (monotone), to 0.01 pt.
        func minimal(_ lo: Double,_ hi: Double,_ pred: (Double) -> Bool) -> Double {
            var lo = lo, hi = hi
            if pred(lo) { return lo }
            while hi-lo > 0.01 {
                let mid = (lo+hi)/2
                if pred(mid) { hi = mid } else { lo = mid }
            }
            return (hi*100).rounded(.up)/100
        }
        let open = 20_000.0
        var w = width.ideal ?? open, h = height.ideal ?? open
        if width == .content || height == .content {
            // The given axis first: grow a range until u_ideal holds without compensation.
            let isWidth = height == .content
            let given = isWidth ? width : height
            if case let .range(_,ideal,maximum) = given, !good(isWidth ? attempt(ideal,open) : attempt(open,ideal)) {
                let pred: (Double) -> Bool = { good(isWidth ? attempt($0,open) : attempt(open,$0)) }
                let x = pred(maximum) ? minimal(ideal,maximum,pred) : maximum
                if isWidth { w = x } else { h = x }
            }
            // The open axis: the smallest extent that keeps the stage and u of the open sheet.
            guard let reference = attempt(w,h) else { return (w,h) }
            let keeps: (Double) -> Bool = { x in
                guard let r = isWidth ? attempt(w,x) : attempt(x,h) else { return false }
                return r.stage <= reference.stage && r.u >= reference.u*(1-1e-4)
            }
            if isWidth { h = minimal(1,open,keeps) } else { w = minimal(1,open,keeps) }
        } else {
            let first = attempt(w,h)
            if first?.status == .surplus {
                // Surplus: each axis shrinks onto the content, never below its minimum.
                if let b = width.bounds, b.lowerBound < w { w = minimal(b.lowerBound,w) { attempt($0,h)?.status == .surplus } }
                if let b = height.bounds, b.lowerBound < h { h = minimal(b.lowerBound,h) { attempt(w,$0)?.status == .surplus } }
            } else if !good(first) {
                // Shortfall: the binding axis grows first (title counts as width).
                let binding = binding(w,h)
                let order = binding == .height ? [false,true] : [true,false]
                for isWidth in order where !good(attempt(w,h)) {
                    guard let b = (isWidth ? width : height).bounds else { continue }
                    let current = isWidth ? w : h
                    guard b.upperBound > current else { continue }
                    let pred: (Double) -> Bool = { good(isWidth ? attempt($0,h) : attempt(w,$0)) }
                    let x = pred(b.upperBound) ? minimal(current,b.upperBound,pred) : b.upperBound
                    if isWidth { w = x } else { h = x }
                }
                // An axis that went to its maximum in vain gives back what the other axis made unnecessary.
                if good(attempt(w,h)) {
                    if let i = width.ideal, w > i { w = minimal(i,w) { good(attempt($0,h)) } }
                    if let b = height.bounds, let i = height.ideal, h > i, b.upperBound >= h { h = minimal(i,h) { good(attempt(w,$0)) } }
                }
            }
        }
        return (w,h)
    }
}
