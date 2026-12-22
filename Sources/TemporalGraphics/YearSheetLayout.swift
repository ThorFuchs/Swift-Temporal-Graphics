import TemporalFoundation

/// How the height of a year view is given (draft E1, §10.2).
public enum YearSheetMode: String, Sendable {
    /// Fixed sheet: width and height given; largest u*, ties to more columns.
    case sheet
    /// Free height (scrolling screen): the most columns that reach u_ideal,
    /// otherwise the largest u*. The height follows from the tiles.
    case scroll
}

/// Year view preset: twelve month tiles with one shared base unit u, the
/// year title and the tile grid (§7.2, §10). Lengths are factors of u.
public struct YearSheetPreset: Equatable, Sendable {
    public var id: String
    /// Tile preset (margin 0, fixed6), including the per-tile decoration zones.
    public var tile: SheetPreset
    /// Admitted column counts; 12 must divide by each.
    public var columns: [Int]
    public var showsTitle: Bool
    public var titleCap, titleGap: Double
    public var margin: Double
    /// Absolute margin floor in pt (print: grip and trim).
    public var marginFloor: Double
    /// Tile gaps G; at least 3 × the largest cell gap of the tile preset.
    public var tileGapX, tileGapY: Double
    /// One column with side images: the image changes sides from tile to tile.
    public var alternatesSides: Bool

    public init(id: String,tile: SheetPreset = .yearTile,columns: [Int] = [1,2,3,4,6],showsTitle: Bool = true,
                titleCap: Double = 3.6,titleGap: Double = 2.4,margin: Double = 2.4,marginFloor: Double = 0,
                tileGapX: Double = 2.6,tileGapY: Double = 2.6,alternatesSides: Bool = true) {
        self.id = id; self.tile = tile; self.columns = columns; self.showsTitle = showsTitle
        self.titleCap = titleCap; self.titleGap = titleGap; self.margin = margin; self.marginFloor = marginFloor
        self.tileGapX = tileGapX; self.tileGapY = tileGapY; self.alternatesSides = alternatesSides
    }

    /// The same preset with decoration zones on every tile.
    public func decorated(_ decoration: SheetDecoration) -> YearSheetPreset {
        var copy = self; copy.tile = tile.decorated(decoration); return copy
    }

    public static let screen = YearSheetPreset(id:"year-screen")
    /// Print: 10 mm margin floor for grip and trim.
    public static let print = YearSheetPreset(id:"year-print",marginFloor:28.35)
}

/// One candidate column count and what it reaches.
public struct YearColumnCandidate: Equatable, Sendable {
    public let columns: Int
    /// u* without compensation.
    public let uStar: Double
    /// u* after stages 1–3 (as far as the fitting policy admits).
    public let uStarCompensated: Double
}

public struct YearSheetReport: Equatable, Sendable {
    public let mode: YearSheetMode
    public let columns: Int
    public let candidates: [YearColumnCandidate]
    /// Shared tile report: status, stage, reserved areas, u, weekday form.
    public let tile: SheetLayoutReport
}

/// Placed year view. All values in pt, origin top left.
public struct YearSheetGeometry: Sendable {
    public struct Title: Equatable, Sendable {
        public let text: String
        public let x, baseline, capHeight, fontSize: Double
    }
    public struct Tile: Sendable {
        /// Reading order (row by row); motif n belongs to tile n.
        public let index: Int
        public let rect: Rect
        /// Month layout in tile coordinates (origin at `rect` top left).
        public let layout: MonthSheetLayout
    }
    public let size: Size
    public let u: Double
    public let columns, rows: Int
    public let title: Title?
    public let tiles: [Tile]
}

/// Solve a year view: one u for all twelve tiles, the same title size
/// (bound by the widest title), identical tile dimensions, and a column
/// choice per §10.2. Compensation follows the month solver (stages 1–4).
public struct YearSheetLayout: Sendable {
    public let geometry: YearSheetGeometry
    public let report: YearSheetReport
    public let preset: YearSheetPreset

    public init(months: [SheetMonth],preset: YearSheetPreset,medium: SheetMedium,size: Size,
                mode: YearSheetMode = .sheet,fitting: SheetFitting = .standard,faces: SheetTypefaces? = nil,
                measurer: any SheetTextMeasurer) throws {
        guard months.count == 12, !preset.columns.isEmpty, preset.columns.allSatisfy({ $0 > 0 && 12 % $0 == 0 }),
              preset.tile.rows == .fixed6, size.width.isFinite, size.width > 0, size.width <= 100_000,
              mode == .scroll || (size.height.isFinite && size.height > 0 && size.height <= 100_000)
        else { throw SheetLayoutError.invalidRequest }
        let faces = faces ?? .standard(for:medium)
        let legibility = try SheetLegibility.of(medium,role:preset.tile.role)
        let metrics = try months.map { try SheetTypeMetrics(month:$0,preset:preset.tile,faces:faces,measurer:measurer) }
        let isPrint: Bool
        if case .print = medium { isPrint = true } else { isPrint = false }
        let year = months[0].year
        let titleCapPerEm = try measurer.capHeightPerEm(fontFamily:faces.title)
        let reference = 100.0
        let titleWidth = preset.showsTitle
            ? try measurer.measure(year,style:TextStyle(fontFamily:faces.title,size:reference,color:"#000000")).width
                / reference/titleCapPerEm : 0
        let solver = YearSheetSolver(months:months,metrics:metrics,preset:preset,legibility:legibility,size:size,
                                     mode:mode,bandShareCap:isPrint ? 0.42 : 1,titleWidth:titleWidth)
        let (placed,report) = try solver.solve(fitting:fitting)
        var tiles: [YearSheetGeometry.Tile] = []
        for (index,item) in placed.tiles.enumerated() {
            tiles.append(.init(index:index,rect:item.rect,
                               layout:MonthSheetLayout(geometry:item.geometry,report:item.report,month:months[index],
                                                       preset:item.preset)))
        }
        let u = report.tile.u
        let title = preset.showsTitle ? YearSheetGeometry.Title(
            text:year,x:placed.titleX,baseline:placed.top+preset.titleCap*u,capHeight:preset.titleCap*u,
            fontSize:preset.titleCap*u/titleCapPerEm) : nil
        geometry = YearSheetGeometry(size:placed.size,u:u,columns:report.columns,rows:12/report.columns,
                                     title:title,tiles:tiles)
        self.report = report
        self.preset = preset
    }
}

struct YearSheetSolver {
    let months: [SheetMonth]
    let metrics: [SheetTypeMetrics]
    let preset: YearSheetPreset
    let legibility: SheetLegibility
    let size: Size
    let mode: YearSheetMode
    let bandShareCap: Double
    /// Year title advance per pt of cap height.
    let titleWidth: Double

    struct Frame { var margin, top, tileWidth, tileHeight, gapX, gapY: Double }
    struct Placed {
        struct Item { let rect: Rect; let geometry: MonthSheetGeometry; let report: SheetLayoutReport; let preset: SheetPreset }
        let size: Size
        let top, titleX: Double
        let tiles: [Item]
    }

    /// Tile preset of tile `index`: one column alternates side images.
    func tilePreset(_ index: Int,columns: Int) -> SheetPreset {
        guard columns == 1, preset.alternatesSides, var side = preset.tile.decoration.side else { return preset.tile }
        side.edge = index % 2 == 0 ? side.edge : (side.edge == .left ? .right : .left)
        var copy = preset.tile; copy.decoration.side = side; return copy
    }
    func tileSolver(_ index: Int,columns: Int,size: Size) -> MonthSheetSolver {
        MonthSheetSolver(preset:tilePreset(index,columns:columns),legibility:legibility,metrics:metrics[index],
                         month:months[index],size:size,bandShareCap:bandShareCap)
    }

    /// Outer frame at u for `columns`; nil when nothing remains for the tiles.
    func frame(u: Double,columns: Int,tileHeight: Double? = nil) -> Frame? {
        let rows = Double(12/columns), c = Double(columns)
        let margin = max(preset.margin*u,preset.marginFloor)
        let head = preset.showsTitle ? (preset.titleCap+preset.titleGap)*u : 0
        let gx = preset.tileGapX*u, gy = preset.tileGapY*u
        let tw = (size.width-2*margin-(c-1)*gx)/c
        let th = tileHeight ?? (size.height-2*margin-head-(rows-1)*gy)/rows
        guard tw > 0, th > 0 else { return nil }
        return Frame(margin:margin,top:margin,tileWidth:tw,tileHeight:th,gapX:gx,gapY:gy)
    }

    func titleFits(u: Double,_ f: Frame) -> Bool {
        !preset.showsTitle || titleWidth*preset.titleCap*u <= size.width-2*f.margin+1e-9
    }

    func allFit(u: Double,columns: Int,_ c: SheetCompression,tileHeight: Double) -> Bool {
        guard let f = frame(u:u,columns:columns,tileHeight:tileHeight), titleFits(u:u,f) else { return false }
        let s = Size(width:f.tileWidth,height:f.tileHeight)
        return (0..<12).allSatisfy { tileSolver($0,columns:columns,size:s).demand(u:u,c).fits }
    }

    /// Smallest tile height at which every tile fits (scroll mode), or nil.
    func naturalTileHeight(u: Double,columns: Int,_ c: SheetCompression) -> Double? {
        guard let f = frame(u:u,columns:columns,tileHeight:1) else { return nil }
        var hi = max(f.tileWidth*4,u*40)
        guard allFit(u:u,columns:columns,c,tileHeight:hi) else { return nil }
        var lo = 0.0
        for _ in 0..<40 {
            let mid = (lo+hi)/2
            if allFit(u:u,columns:columns,c,tileHeight:mid) { hi = mid } else { lo = mid }
        }
        return hi
    }

    func fits(u: Double,columns: Int,_ c: SheetCompression) -> Bool {
        switch mode {
        case .sheet:
            guard let f = frame(u:u,columns:columns) else { return false }
            return allFit(u:u,columns:columns,c,tileHeight:f.tileHeight)
        case .scroll:
            return naturalTileHeight(u:u,columns:columns,c) != nil
        }
    }

    func uStar(columns: Int,_ c: SheetCompression,ceiling: Double? = nil) -> Double {
        var lo = 0.2, hi = (ceiling ?? legibility.uMax)*1.0001
        guard fits(u:lo,columns:columns,c) else { return 0 }
        if fits(u:hi,columns:columns,c) { return hi }
        for _ in 0..<40 {
            let mid = (lo+hi)/2
            if fits(u:mid,columns:columns,c) { lo = mid } else { hi = mid }
        }
        return lo
    }

    var stage3Areas: [SheetReservedArea] {
        SheetReservedArea.allCases.filter { $0 != .dayNumber && ($0 != .decoration || preset.tile.decoration.isCompressible) }
    }

    /// Admitted compression steps in order, with the trace label of each.
    func steps(maxStage: Int) -> [(String,SheetCompression)] {
        var list: [(String,SheetCompression)] = [("0",SheetCompression())]
        if maxStage >= 1 { list.append(("1",SheetCompression(t1:1,stage:1))) }
        if maxStage >= 2 { list.append(("2",SheetCompression(t1:1,t2:1,stage:2))) }
        if maxStage >= 3 {
            var reserved: [SheetReservedArea] = []
            for area in stage3Areas {
                reserved.append(area)
                list.append(("3:"+reserved.map(\.rawValue).joined(separator:"+"),
                             SheetCompression(t1:1,t2:1,reserved:reserved,stage:3)))
            }
        }
        return list
    }

    func solve(fitting: SheetFitting) throws -> (Placed,YearSheetReport) {
        let ideal = legibility.uIdeal, maxStage = fitting.maxStage
        let steps = steps(maxStage:maxStage)
        let candidates = preset.columns.sorted().map { c in
            YearColumnCandidate(columns:c,uStar:uStar(columns:c,steps[0].1),
                                uStarCompensated:uStar(columns:c,steps[steps.count-1].1))
        }
        // Column choice (§10.2). Sheet: among the counts that reach u_ideal with
        // the admitted stages, the largest u* without compensation; otherwise the
        // largest compensated u*. Scroll: the most columns that reach u_ideal.
        // Ties within 1 %: on a sheet the count that leaves the least height
        // unused, then more columns.
        func tied(_ list: [YearColumnCandidate],by value: (YearColumnCandidate) -> Double) -> [YearColumnCandidate] {
            let top = list.map(value).max() ?? 0
            return list.filter { value($0) >= top*0.99 }
        }
        let reaching = candidates.filter { $0.uStarCompensated >= ideal }
        let shortlist: [YearColumnCandidate]
        switch (mode,reaching.isEmpty) {
        case (_,true): shortlist = tied(candidates,by:\.uStarCompensated)
        case (.sheet,false): shortlist = tied(reaching,by:\.uStar)
        case (.scroll,false): shortlist = [reaching.max { $0.columns < $1.columns }!]
        }
        guard mode == .sheet, shortlist.count > 1 else {
            return try run(columns:shortlist.max { $0.columns < $1.columns }!.columns,steps:steps,maxStage:maxStage,candidates:candidates)
        }
        var results: [(columns: Int,unused: Double,result: (Placed,YearSheetReport))] = []
        for candidate in shortlist.sorted(by:{ $0.columns > $1.columns }) {
            let r = try run(columns:candidate.columns,steps:steps,maxStage:maxStage,candidates:candidates)
            let bottom = r.0.tiles.map { $0.rect.y+$0.rect.height }.max() ?? 0
            results.append((candidate.columns,size.height-bottom,r))
        }
        let least = results.map(\.unused).min()!
        return results.first { $0.unused <= least+0.02*size.height }!.result
    }

    private func run(columns: Int,steps: [(String,SheetCompression)],maxStage: Int,
                     candidates: [YearColumnCandidate]) throws -> (Placed,YearSheetReport) {
        let ideal = legibility.uIdeal
        var trace: [SheetLayoutReport.Step] = []
        // Screen scroll: u_ideal is the target, more only makes the page longer.
        let ceiling = mode == .scroll ? ideal : legibility.uMax
        for (index,(label,c)) in steps.enumerated() {
            let star = uStar(columns:columns,c,ceiling:index == 0 ? ceiling : ideal)
            trace.append(.init(stage:label,uStar:star))
            if star >= ideal {
                let u = index == 0 ? min(star,ceiling) : ideal
                let relaxed = index == 0 ? c : relax(columns:columns,c)
                let status: SheetStatus = index == 0 && mode == .sheet && star >= legibility.uMax ? .surplus : .ok
                return place(u:u,columns:columns,relaxed,status:status,uStar:star,trace:trace,candidates:candidates)
            }
        }
        let last = trace.last?.uStar ?? 0, c = steps[steps.count-1].1
        guard maxStage >= 4, last >= legibility.uMin else {
            let needed = maxStage < 4 ? max(1,maxStage+1) : 5
            throw SheetLayoutError.doesNotFit(SheetLayoutReport(
                status:.bottleneck,stage:needed,reserved:c.reserved,u:0,uStar:last,
                trace:trace+candidates.map { .init(stage:"columns:\($0.columns)",uStar:$0.uStarCompensated) },
                binding:nil,deficit:[:],suggestion:nil,weekdayForm:nil,titleAbbreviated:false))
        }
        var reduced = c; reduced.stage = 4
        return place(u:last,columns:columns,reduced,status:.reduced,uStar:last,trace:trace,candidates:candidates)
    }

    /// Smallest uniform t (spacing and padding) that still reaches u_ideal.
    private func relax(columns: Int,_ c: SheetCompression) -> SheetCompression {
        func make(_ t: Double) -> SheetCompression {
            var copy = c
            copy.t1 = t
            if c.stage >= 2 { copy.t2 = t }
            return copy
        }
        var lo = 0.0, hi = 1.0
        for _ in 0..<20 {
            let mid = (lo+hi)/2
            if uStar(columns:columns,make(mid),ceiling:legibility.uIdeal) >= legibility.uIdeal { hi = mid } else { lo = mid }
        }
        return make(hi)
    }

    private func place(u: Double,columns: Int,_ c: SheetCompression,status: SheetStatus,uStar: Double,
                       trace: [SheetLayoutReport.Step],candidates: [YearColumnCandidate]) -> (Placed,YearSheetReport) {
        let rows = 12/columns
        let tileHeight = mode == .scroll ? naturalTileHeight(u:u,columns:columns,c) : nil
        let f = frame(u:u,columns:columns,tileHeight:tileHeight)!
        let head = preset.showsTitle ? (preset.titleCap+preset.titleGap)*u : 0
        let tileSize = Size(width:f.tileWidth,height:f.tileHeight)
        func solveTiles(_ c: SheetCompression) -> [(MonthSheetGeometry,SheetLayoutReport,SheetPreset)] {
            (0..<12).map { index in
                let solver = tileSolver(index,columns:columns,size:tileSize)
                let (g,r) = solver.finish(u:u,c,status:status,uStar:uStar,trace:trace)
                return (g,r,solver.preset)
            }
        }
        var solved = solveTiles(c)
        // All twelve titles abbreviated or none.
        if solved.contains(where:{ $0.1.titleAbbreviated }) {
            var all = c; all.abbreviatesTitle = true
            solved = solveTiles(all)
        }
        // Tiles end where their reference grid ends (fixed6: the same for all).
        // A sheet's remaining height widens the row gaps up to 3 G; the rest stays below.
        let used = solved.map { max($0.0.size.height-$0.0.margins.bottom,$0.0.side.map { $0.rect.y+$0.rect.height } ?? 0) }
            .max() ?? f.tileHeight
        var gapY = f.gapY
        if mode == .sheet, rows > 1 {
            let rest = Double(rows)*(f.tileHeight-used)
            gapY += min(rest/Double(rows-1),2*f.gapY)
        }
        var items: [Placed.Item] = []
        for (index,(g,r,tilePreset)) in solved.enumerated() {
            let x = f.margin+Double(index%columns)*(f.tileWidth+f.gapX)
            let y = f.top+head+Double(index/columns)*(used+gapY)
            items.append(.init(rect:Rect(x:x,y:y,width:f.tileWidth,height:used),geometry:g,report:r,preset:tilePreset))
        }
        // The year title starts on the first tile's content edge.
        let titleX = items[0].rect.x+items[0].geometry.title.x
        let height = mode == .scroll ? 2*f.margin+head+Double(rows)*used+Double(rows-1)*gapY : size.height
        let placed = Placed(size:Size(width:size.width,height:height),top:f.top,titleX:titleX,tiles:items)
        return (placed,YearSheetReport(mode:mode,columns:columns,candidates:candidates,tile:items[0].report))
    }
}
