import TemporalCore
import TemporalFoundation
import TemporalDesign

/// Month list: the last form of the month fallback chain (draft E1 §3.6, §5:
/// generous → compact → list). Every day is one line, „12 MI“, flowed into
/// one to six columns; a week break adds space and a hairline. The list
/// keeps the same base unit u as the sheets (cap height of the day number),
/// so it reads as the same family at the same size.
///
/// Column choice: the fewest columns that reach u_ideal without compensation
/// (a list reads down); otherwise the largest u (within 1 %), then the lowest
/// stage, then the fewest columns. A narrow strip becomes a single column (the
/// classic strip calendar); a small square becomes three or four columns.
public struct MonthListPreset: Equatable, Sendable {
    public var id = "month-list"
    public var titleCap = SheetToken(1.6,1.2)
    public var titleGap = SheetToken(1.1,0.6)
    /// Baseline to baseline of two day lines.
    public var linePitch = SheetToken(1.9,1.5)
    /// Extra space before the first day of a week.
    public var weekGap = SheetToken(0.7,0.35)
    public var columnGap = SheetToken(1.8,1.0)
    /// Day number to weekday label.
    public var labelGap = SheetToken(0.55,0.4)
    public var weekdayCap = 0.62
    public var margin = SheetToken(1.4,0.7)
    public var maxColumns = 6
    public var titleShowsYear = true
    /// Room after the weekday label for up to three marks.
    public var markReserve = false
    public init() {}
    public static let standard = MonthListPreset()
}

/// Placed geometry of a month list. All values in pt, origin top left.
public struct MonthListGeometry: Equatable, Sendable {
    public struct Entry: Equatable, Sendable {
        public let day: CivilDate
        public let number: Int
        /// Column of the day in the display week, 0…6 (index into `SheetMonth.weekdays`).
        public let weekday: Int
        public let column: Int
        public let baseline: Double
        /// First day of a display week that is not the first line of its column.
        public let startsWeek: Bool
    }
    public let size: Size
    public let u: Double
    public let faces: SheetTypefaces
    public let dayFontSize, weekdayFontSize, weekdayCap: Double
    /// Inline holiday names: regular face at the weekday cap height.
    public let nameFontSize: Double
    public let title: MonthSheetGeometry.Title
    public let columns: Int
    public let columnX: [Double]
    public let columnWidth: Double
    /// Width of the widest day number; numbers are right-aligned in it.
    public let numberWidth: Double
    public let labelGap: Double
    public let weekdayWidth: Double
    public let entries: [Entry]
    /// Hairlines between weeks, one per week break inside a column.
    public let weekRules: [Rect]
    public let marksReserved: Bool
}

struct MonthListMetrics {
    let capPerEm: [String: Double]
    let faces: SheetTypefaces
    let widestDay: Double
    let weekday: Double
    let title: Double, titleAbbreviated: Double
    let titleNameLead: Double, titleAbbreviatedLead: Double

    init(month: SheetMonth,preset: MonthListPreset,faces: SheetTypefaces,measurer: any SheetTextMeasurer) throws {
        var caps: [String: Double] = [:]
        for face in [faces.day,faces.weekday,faces.weekNumber,faces.title,faces.titleYear] {
            let c = try measurer.capHeightPerEm(fontFamily:face)
            guard c.isFinite, c > 0.2, c < 1.5 else { throw GraphicsError.invalidText }
            caps[face] = c
        }
        let r = 100.0
        func width(_ s: String,_ face: String) throws -> Double {
            let m = try measurer.measure(s,style:TextStyle(fontFamily:face,size:r,color:"#000000"))
            guard m.width.isFinite, m.width > 0 else { throw GraphicsError.invalidText }
            return m.width/r/caps[face]!
        }
        capPerEm = caps; self.faces = faces
        widestDay = try (1...31).map { try width(String($0),faces.day) }.max()!
        guard let labels = month.weekdayLabels[.short] else { throw GraphicsError.invalidText }
        weekday = try labels.map { try width($0,faces.weekday) }.max()!
        func measureTitle(_ name: String) throws -> (Double,Double) {
            guard preset.titleShowsYear else { return (try width(name,faces.title),0) }
            let lead = try width(name+" ",faces.title)
            return (lead+(try width(month.year,faces.titleYear)),lead)
        }
        (title,titleNameLead) = try measureTitle(month.monthName)
        (titleAbbreviated,titleAbbreviatedLead) = try measureTitle(month.monthAbbreviation)
    }
    func size(_ face: String,cap: Double) -> Double { cap/capPerEm[face]! }
}

struct MonthListSolver {
    let preset: MonthListPreset
    let legibility: SheetLegibility
    let metrics: MonthListMetrics
    let month: SheetMonth
    let size: Size

    /// Days in display order with their week column.
    var days: [(date: CivilDate,number: Int,weekday: Int)] {
        month.projection.cells.enumerated().compactMap { index,cell in
            guard case let .day(date) = cell, case let .day(_,_,number) = date.granule else { return nil }
            return (date,number,index%7)
        }
    }

    /// Days of each column: balanced flow, column k holds lines k·n ..< (k+1)·n.
    func split(columns n: Int) -> [[(date: CivilDate,number: Int,weekday: Int)]] {
        let all = days, per = (all.count+n-1)/n
        return stride(from:0,to:all.count,by:per).map { Array(all[$0..<min($0+per,all.count)]) }
    }

    struct Demand {
        var fits: Bool
        var fitsWidth, fitsHeight, fitsTitle: Bool
        var margin, titleCap, titleGap, pitch, weekGap, columnGap, labelGap, weekdayCap: Double
        var columnNeed, columnAvailable, blockHeight, heightAvailable: Double
        var titleWidth: Double
        var abbreviated: Bool
    }

    func demand(u: Double,columns n: Int,t: Double,abbreviate: Bool) -> Demand {
        let p = preset, m = metrics
        let margin = p.margin.at(t)*u
        let titleCap = (abbreviate ? p.titleCap.minimum : p.titleCap.ideal)*u
        let titleGap = p.titleGap.at(t)*u, pitch = p.linePitch.at(t)*u, weekGap = p.weekGap.at(t)*u
        let columnGap = p.columnGap.at(t)*u, labelGap = p.labelGap.at(t)*u
        let weekdayCap = max(p.weekdayCap*u,legibility.weekdayFloor)
        let marks = p.markReserve ? 0.3*u+3*0.4*u+2*0.25*u : 0
        let columnNeed = m.widestDay*u+labelGap+m.weekday*weekdayCap+marks
        let W = size.width-2*margin
        let columnAvailable = (W-Double(n-1)*columnGap)/Double(n)
        var blockHeight = 0.0
        for column in split(columns:n) {
            let breaks = column.dropFirst().filter { $0.weekday == 0 }.count
            blockHeight = max(blockHeight,u+Double(column.count-1)*pitch+Double(breaks)*weekGap)
        }
        let heightAvailable = size.height-2*margin-titleCap-titleGap
        let titleWidth = (abbreviate ? m.titleAbbreviated : m.title)*titleCap
        let fw = columnAvailable >= columnNeed-1e-9, fh = heightAvailable >= blockHeight-1e-9
        let ft = titleWidth <= W+1e-9
        return Demand(fits:fw && fh && ft && W > 0,fitsWidth:fw,fitsHeight:fh,fitsTitle:ft,margin:margin,
                      titleCap:titleCap,titleGap:titleGap,pitch:pitch,weekGap:weekGap,columnGap:columnGap,
                      labelGap:labelGap,weekdayCap:weekdayCap,columnNeed:columnNeed,columnAvailable:columnAvailable,
                      blockHeight:blockHeight,heightAvailable:heightAvailable,titleWidth:titleWidth,abbreviated:abbreviate)
    }

    func uStar(columns n: Int,t: Double,abbreviate: Bool) -> Double {
        var lo = 0.2, hi = legibility.uMax*1.0001
        func fits(_ u: Double) -> Bool { demand(u:u,columns:n,t:t,abbreviate:abbreviate).fits }
        if !fits(lo) {
            guard let first = (1...64).lazy.map({ lo+(hi-lo)*Double($0)/64 }).first(where:fits) else { return 0 }
            lo = first
        }
        if fits(hi) { return hi }
        for _ in 0..<48 {
            let mid = (lo+hi)/2
            if fits(mid) { lo = mid } else { hi = mid }
        }
        return lo
    }

    /// Best outcome for one column count: (u, stage, t, abbreviate, uStar, trace).
    struct Candidate {
        let columns: Int, u: Double, stage: Int, t: Double, abbreviate: Bool, uStar: Double
        let trace: [SheetLayoutReport.Step]
    }

    func candidate(columns n: Int,maxStage: Int) -> Candidate? {
        let ideal = legibility.uIdeal
        var trace: [SheetLayoutReport.Step] = []
        let u0 = uStar(columns:n,t:0,abbreviate:false)
        trace.append(.init(stage:"\(n) columns: 0",uStar:u0))
        if u0 >= ideal {
            return Candidate(columns:n,u:min(u0,legibility.uMax),stage:0,t:0,abbreviate:false,uStar:u0,trace:trace)
        }
        guard maxStage >= 1 else { return nil }
        let u1 = uStar(columns:n,t:1,abbreviate:false)
        trace.append(.init(stage:"\(n) columns: 1",uStar:u1))
        if u1 >= ideal {
            var lo = 0.0, hi = 1.0
            for _ in 0..<24 {
                let mid = (lo+hi)/2
                if uStar(columns:n,t:mid,abbreviate:false) >= ideal { hi = mid } else { lo = mid }
            }
            return Candidate(columns:n,u:ideal,stage:1,t:hi,abbreviate:false,uStar:u1,trace:trace)
        }
        guard maxStage >= 3 else { return nil }
        let u3 = uStar(columns:n,t:1,abbreviate:true)
        trace.append(.init(stage:"\(n) columns: 3:title",uStar:u3))
        if u3 >= ideal { return Candidate(columns:n,u:ideal,stage:3,t:1,abbreviate:true,uStar:u3,trace:trace) }
        guard maxStage >= 4, max(u1,u3) >= legibility.uMin else { return nil }
        let abbreviate = u3 > u1
        return Candidate(columns:n,u:max(u1,u3),stage:4,t:1,abbreviate:abbreviate,uStar:max(u1,u3),trace:trace)
    }

    func solve(fitting: SheetFitting) throws -> (MonthListGeometry,SheetLayoutReport) {
        guard [size.width,size.height].allSatisfy({ $0.isFinite && $0 > 0 && $0 <= 100_000 }),
              (1...7).contains(preset.maxColumns)
        else { throw SheetLayoutError.invalidRequest }
        let maxStage = fitting.maxStage
        let candidates = (1...preset.maxColumns).compactMap { candidate(columns:$0,maxStage:maxStage) }
        let trace = (1...preset.maxColumns).flatMap { n -> [SheetLayoutReport.Step] in
            candidates.first { $0.columns == n }?.trace ?? [.init(stage:"\(n) columns",uStar:uStar(columns:n,t:1,abbreviate:true))]
        }
        guard let top = candidates.map(\.u).max() else {
            // Even the minimum does not fit: report the best column count at u_min.
            let best = (1...preset.maxColumns).max { uStar(columns:$0,t:1,abbreviate:true) < uStar(columns:$1,t:1,abbreviate:true) }!
            let d = demand(u:legibility.uMin,columns:best,t:1,abbreviate:true)
            var deficit: [SheetBinding: Double] = [:]
            if !d.fitsWidth { deficit[.width] = (d.columnNeed-d.columnAvailable)*Double(best) }
            if !d.fitsHeight { deficit[.height] = d.blockHeight-d.heightAvailable }
            if !d.fitsTitle { deficit[.title] = d.titleWidth-(size.width-2*d.margin) }
            throw SheetLayoutError.doesNotFit(SheetLayoutReport(
                status:.bottleneck,stage:maxStage >= 4 ? 5 : maxStage+1,reserved:[],u:0,
                uStar:uStar(columns:best,t:1,abbreviate:true),trace:trace,
                binding:deficit.max { $0.value < $1.value }?.key,deficit:deficit,suggestion:nil,
                weekdayForm:.short,titleAbbreviated:true))
        }
        // A list reads down: the fewest columns that reach u_ideal without compensation;
        // otherwise the largest u (within 1 %), then the lowest stage, then fewer columns.
        let pick = candidates.first { $0.stage == 0 } ?? candidates.filter { $0.u >= top*0.99 }
            .min { ($0.stage,$0.columns) < ($1.stage,$1.columns) }!
        return place(pick,trace:trace)
    }

    func place(_ c: Candidate,trace: [SheetLayoutReport.Step]) -> (MonthListGeometry,SheetLayoutReport) {
        let u = c.u, m = metrics
        let d = demand(u:u,columns:c.columns,t:c.t,abbreviate:c.abbreviate)
        // Remaining width widens the columns (room for holiday names); height stays below (v-align top).
        let columnWidth = d.columnAvailable
        let left = d.margin, top = d.margin
        let columnX = (0..<c.columns).map { left+Double($0)*(columnWidth+d.columnGap) }
        let title = MonthSheetGeometry.Title(
            x:left,baseline:top+d.titleCap,capHeight:d.titleCap,fontSize:m.size(m.faces.title,cap:d.titleCap),
            yearFontSize:m.size(m.faces.titleYear,cap:d.titleCap),width:d.titleWidth,
            yearOffset:(c.abbreviate ? m.titleAbbreviatedLead : m.titleNameLead)*d.titleCap,abbreviated:c.abbreviate)
        let blockTop = top+d.titleCap+d.titleGap
        var entries: [MonthListGeometry.Entry] = [], rules: [Rect] = []
        for (k,column) in split(columns:c.columns).enumerated() {
            var baseline = blockTop+u
            for (i,day) in column.enumerated() {
                let startsWeek = i > 0 && day.weekday == 0
                if i > 0 { baseline += d.pitch+(startsWeek ? d.weekGap : 0) }
                if startsWeek {
                    // Hairline in the middle of the space between the weeks' lines.
                    let previous = baseline-d.pitch-d.weekGap
                    let y = (previous+0.3*u+baseline-u)/2
                    rules.append(Rect(x:columnX[k],y:y,width:columnWidth,height:0))
                }
                entries.append(.init(day:day.date,number:day.number,weekday:day.weekday,column:k,
                                     baseline:baseline,startsWeek:startsWeek))
            }
        }
        let geometry = MonthListGeometry(
            size:size,u:u,faces:m.faces,dayFontSize:m.size(m.faces.day,cap:u),
            weekdayFontSize:m.size(m.faces.weekday,cap:d.weekdayCap),weekdayCap:d.weekdayCap,
            nameFontSize:m.size(m.faces.weekNumber,cap:d.weekdayCap),
            title:title,columns:c.columns,columnX:columnX,columnWidth:columnWidth,
            numberWidth:m.widestDay*u,labelGap:d.labelGap,weekdayWidth:m.weekday*d.weekdayCap,
            entries:entries,weekRules:rules,marksReserved:preset.markReserve)
        let status: SheetStatus = c.stage == 4 ? .reduced : (c.uStar >= legibility.uMax ? .surplus : .ok)
        let report = SheetLayoutReport(status:status,stage:c.stage,reserved:c.abbreviate ? [.title] : [],u:u,uStar:c.uStar,
                                       trace:trace,binding:nil,deficit:[:],suggestion:nil,weekdayForm:.short,
                                       titleAbbreviated:c.abbreviate)
        return (geometry,report)
    }
}

/// Solved month list: geometry, report and the month it shows.
public struct MonthListLayout: Sendable {
    public let geometry: MonthListGeometry
    public let report: SheetLayoutReport
    public let month: SheetMonth
    public let preset: MonthListPreset

    public init(month: SheetMonth,preset: MonthListPreset = .standard,medium: SheetMedium,size: Size,
                fitting: SheetFitting = .standard,faces: SheetTypefaces? = nil,measurer: any SheetTextMeasurer) throws {
        let legibility = try SheetLegibility.of(medium,role:.month)
        let metrics = try MonthListMetrics(month:month,preset:preset,faces:faces ?? .standard(for:medium),measurer:measurer)
        let solver = MonthListSolver(preset:preset,legibility:legibility,metrics:metrics,month:month,size:size)
        (geometry,report) = try solver.solve(fitting:fitting)
        self.month = month; self.preset = preset
    }
}

/// Result of a month request that may follow the fallback chain.
public enum MonthSheetOutcome: Sendable {
    case sheet(MonthSheetLayout)
    /// The sheet did not fit: the list, with the sheet's bottleneck report.
    case list(MonthListLayout,bottleneck: SheetLayoutReport)
}

extension MonthSheetLayout {
    /// Solve the sheet; on a bottleneck that suggests a fallback, follow the
    /// chain (generous → compact → list) and say so in the outcome. This is
    /// the caller's explicit decision (E1 §3.6): the plain initializer still
    /// refuses with the report.
    public static func resolve(month: SheetMonth,preset: SheetPreset,medium: SheetMedium,size: Size,
                               fitting: SheetFitting = .standard,faces: SheetTypefaces? = nil,
                               list: MonthListPreset = .standard,
                               measurer: any SheetTextMeasurer) throws -> MonthSheetOutcome {
        var current = preset
        var first: SheetLayoutReport?
        while true {
            do {
                let layout = try MonthSheetLayout(month:month,preset:current,medium:medium,size:size,fitting:fitting,
                                                  faces:faces,measurer:measurer)
                return .sheet(layout)
            } catch let SheetLayoutError.doesNotFit(report) {
                if first == nil { first = report }
                guard let next = report.suggestion else { throw SheetLayoutError.doesNotFit(first!) }
                if next == list.id {
                    var listPreset = list
                    listPreset.markReserve = list.markReserve || preset.markReserve > 0
                    // The end of the chain: when even the list does not fit, the first report stands.
                    guard let layout = try? MonthListLayout(month:month,preset:listPreset,medium:medium,size:size,
                                                            fitting:fitting,faces:faces,measurer:measurer)
                    else { throw SheetLayoutError.doesNotFit(first!) }
                    return .list(layout,bottleneck:first!)
                }
                // Folio entries have no place in a compact sheet or the list: the chain ends here.
                guard current.folioLines == 0 || SheetPreset.named(next)?.numberPlacement == .topLeft
                else { throw SheetLayoutError.doesNotFit(first!) }
                guard let named = SheetPreset.named(next), named.id != current.id else { throw SheetLayoutError.doesNotFit(first!) }
                // The next preset keeps the decoration, the marks and the legend of the request.
                var successor = named.decorated(current.decoration)
                successor.markReserve = current.markReserve
                successor.legendEntries = current.legendEntries
                successor.verticalAlignment = current.verticalAlignment
                current = successor
            }
        }
    }
}

/// Draws a month list in the theme of the sheets.
public struct MonthListRenderer: Sendable {
    public let tokens: DesignTokens
    public let measurer: any SheetTextMeasurer
    public init(tokens: DesignTokens,measurer: any SheetTextMeasurer) {
        self.tokens = tokens; self.measurer = measurer
    }

    public func scene(_ layout: MonthListLayout,theme name: ThemeName,emphasizedWeekdays: Set<Weekday> = [.sunday],
                      marks: SheetMarks = SheetMarks()) throws -> TemporalScene {
        let theme = try tokens.theme(name), f = try tokens.foundation(for:name)
        let g = layout.geometry, month = layout.month, faces = g.faces
        let days = Set(g.entries.map(\.day))
        guard Set(marks.marks.keys).isSubset(of:days) else { throw GraphicsError.invalidAnchor }
        guard marks.marks.values.allSatisfy({ (1...3).contains($0.count) }) else { throw GraphicsError.annotationOverflow }
        if !marks.marks.isEmpty, !g.marksReserved { throw GraphicsError.unsupportedMode }
        guard marks.holidays.values.allSatisfy({ !$0.isEmpty && $0.allSatisfy { !$0.isEmpty && $0.count <= 80 } })
        else { throw GraphicsError.invalidText }
        guard let labels = month.weekdayLabels[.short] else { throw GraphicsError.invalidText }
        func text(_ value: String,x: Double,baseline: Double,size: Double,family: String,color: String,
                  role: ComponentRole,anchor: CivilDate? = nil,label: String? = nil) -> SceneElement {
            SceneElement(role:role,anchor:anchor,primitive:.text(value,x:x,baseline:baseline,
                         style:TextStyle(fontFamily:family,size:size,color:color)),accessibilityLabel:label)
        }
        func width(_ value: String,size: Double,family: String) throws -> Double {
            try measurer.measure(value,style:TextStyle(fontFamily:family,size:size,color:theme.ink)).width
        }
        var elements = [SceneElement(role:.surface,primitive:.rect(Rect(x:0,y:0,width:g.size.width,height:g.size.height),
                                                                    fill:theme.paper,stroke:nil,strokeWidth:0,radius:0))]
        let name = g.title.abbreviated ? month.monthAbbreviation : month.monthName
        elements.append(text(name,x:g.title.x,baseline:g.title.baseline,size:g.title.fontSize,family:faces.title,
                             color:theme.ink,role:.periodTitle,label:"\(month.monthName) \(month.year)"))
        if layout.preset.titleShowsYear {
            elements.append(text(month.year,x:g.title.x+g.title.yearOffset,baseline:g.title.baseline,size:g.title.yearFontSize,
                                 family:faces.titleYear,color:theme.muted,role:.periodTitle))
        }
        for rule in g.weekRules {
            elements.append(SceneElement(role:.cellDivider,primitive:.rect(
                Rect(x:rule.x,y:rule.y-f.stroke.hairline/2,width:rule.width,height:f.stroke.hairline),
                fill:theme.rule,stroke:nil,strokeWidth:0,radius:0)))
        }
        let nameSize = g.nameFontSize
        for entry in g.entries {
            let x0 = g.columnX[entry.column]
            let holiday = marks.holidays[entry.day]
            let warm = holiday != nil || emphasizedWeekdays.contains(month.weekdays[entry.weekday])
            let value = String(entry.number)
            let w = try width(value,size:g.dayFontSize,family:faces.day)
            elements.append(text(value,x:x0+g.numberWidth-w,baseline:entry.baseline,size:g.dayFontSize,family:faces.day,
                                 color:warm ? theme.warmInk : theme.ink,role:.dayNumber,anchor:entry.day,
                                 label:"\(entry.number). \(month.monthName), \(month.weekdayNames[entry.weekday])"
                                     + (holiday.map { ": " + $0.joined(separator:", ") } ?? "")))
            let labelX = x0+g.numberWidth+g.labelGap
            elements.append(text(labels[entry.weekday],x:labelX,baseline:entry.baseline,size:g.weekdayFontSize,
                                 family:faces.weekday,color:warm ? theme.warmInk : theme.muted,role:.weekdayLabel,
                                 anchor:entry.day,label:month.weekdayNames[entry.weekday]))
            var x = labelX+g.weekdayWidth+0.3*g.u
            if let row = marks.marks[entry.day] {
                let r = 0.2*g.u
                for (i,mark) in row.enumerated() {
                    let cx = x+r+Double(i)*(2*r+0.25*g.u)
                    elements.append(SheetMarkGlyph.element(mark,date:entry.day,cx:cx,cy:entry.baseline-g.u/2,r:r,theme:theme))
                }
                x += Double(row.count)*(2*r+0.25*g.u)
            }
            // Holiday names inline where the column has room; the accessible name always carries them.
            if let names = holiday {
                let value = names.joined(separator:", ")
                let start = g.marksReserved ? labelX+g.weekdayWidth+0.3*g.u+3*0.4*g.u+2*0.25*g.u+0.3*g.u : x+0.2*g.u
                if try start+width(value,size:nameSize,family:faces.weekNumber) <= x0+g.columnWidth {
                    elements.append(text(value,x:start,baseline:entry.baseline,size:nameSize,family:faces.weekNumber,
                                         color:theme.muted,role:.contentBody,anchor:entry.day))
                }
            }
        }
        return TemporalScene(size:g.size,title:"\(month.monthName) \(month.year)",elements:elements)
    }
}

/// Distinct mark shapes, not only colours: dot, diamond, cross (as TG05).
enum SheetMarkGlyph {
    static func element(_ mark: AnnotationMark,date: CivilDate,cx: Double,cy: Double,r: Double,theme: DesignTokens.Theme) -> SceneElement {
        func pt(_ dx: Double,_ dy: Double) -> Point { Point(x:cx+dx,y:cy+dy) }
        let t = r*0.38
        let (role,shape): (ComponentRole,Primitive) = switch mark {
        case .accent: (.annotationDot,.circle(x:cx,y:cy,radius:r,fill:theme.accent))
        case .warm: (.annotationGlyph,.polygon([pt(0,-r*1.15),pt(r*1.15,0),pt(0,r*1.15),pt(-r*1.15,0)],fill:theme.warm))
        case .secondary: (.annotationGlyph,.polygon([pt(-t,-r),pt(t,-r),pt(t,-t),pt(r,-t),pt(r,t),pt(t,t),pt(t,r),
                                                     pt(-t,r),pt(-t,t),pt(-r,t),pt(-r,-t),pt(-t,-t)],fill:theme.secondary))
        }
        return SceneElement(role:role,anchor:date,primitive:shape,accessibilityLabel:mark.rawValue)
    }
}
