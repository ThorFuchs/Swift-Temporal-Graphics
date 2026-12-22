import TemporalCore
import TemporalFoundation

// TG11 — day and week sheets in the TG10 design system (draft E2, 2026-12-22).
//
// u stays the system unit: the cap height of the day number in a week strip,
// week grid and month sheet. The day card enlarges only its day number (5 u,
// in stage 3d 3.2 u); every other role keeps the month's multiples of u, so a
// day, a week and a month at the same u read as one family.

/// The four day and week views (E2 §3).
public enum DayWeekSheetView: String, CaseIterable, Sendable {
    case dayCard = "day-card", dayFolio = "day-folio", weekStrip = "week-strip", weekGrid = "week-grid"
    public var isWeek: Bool { self == .weekStrip || self == .weekGrid }
}

/// How the days of a view are arranged. `auto` lets the solver choose (E2 §3.4):
/// the lowest stage wins, then the medium's preference (print 4 + 3, screen 7 × 1),
/// and among reduced candidates the largest u.
public enum DayWeekArrangement: String, CaseIterable, Sendable {
    case auto
    /// Day card: one column, centred or leading.
    case card
    /// Day folio: date column beside the entries, or above them (tilted below about 2:1).
    case beside, stacked
    /// Week strip: seven fields in a row, or seven lines down.
    case horizontal, vertical
    /// Week grid: seven columns, or Monday–Thursday above Friday–Sunday and the notes field.
    case sevenColumns = "7x1", fourThree = "4+3"

    static func candidates(_ view: DayWeekSheetView,print: Bool,entries: Bool) -> [DayWeekArrangement] {
        switch view {
        case .dayCard: [.card]
        case .dayFolio: [.beside,.stacked]
        // A horizontal strip has no room for entries: it is no candidate when the week carries some.
        case .weekStrip: entries ? [.vertical] : [.horizontal,.vertical]
        case .weekGrid: print ? [.fourThree,.sevenColumns] : [.sevenColumns,.fourThree]
        }
    }
}

public enum SheetHorizontalAlignment: String, Sendable { case leading, center }

/// Field look: a tinted surface (screen strip) or a hairline on top (planner).
public enum DayWeekFieldStyle: String, Sendable { case surface, rule }

/// Geometry preset of a day or week sheet. Lengths are factors of u.
public struct DayWeekSheetPreset: Equatable, Sendable {
    public var id: String
    public var view: DayWeekSheetView
    public var arrangement = DayWeekArrangement.auto
    public var margin = SheetToken(1.6,1.0)
    /// Week title („14.–20. Dezember 2026“): ideal cap; stage 3b uses the minimum.
    public var titleCap = SheetToken(1.8,1.3)
    public var titleGap = SheetToken(1.5,0.9)
    // Day card (E2 §3.1).
    public var cardWeekdayCap = 0.8
    /// The large day number; stage 3d gives way to the minimum.
    public var bigNumber = SheetToken(5.0,3.2)
    public var monthCap = 1.0
    public var weekdayToNumber = SheetToken(1.2,0.8)
    public var numberToMonth = SheetToken(1.4,0.9)
    public var monthToHoliday = SheetToken(0.9,0.6)
    public var cardAlignment = SheetHorizontalAlignment.center
    // Labels and fields (strip, grid).
    public var labelCap = 0.62
    /// Preferred weekday form first; later forms in stage 3a only.
    public var weekdayForms: [WeekdaySymbolForm] = [.wide,.short,.narrow]
    public var cellWidth = SheetToken(3.1,2.3)
    /// Least field height of a grid: room to write (the rest of the height is added).
    public var cellHeight = SheetToken(7.0,3.4)
    public var padding = SheetToken(0.55,0.3)
    public var gap = SheetToken(0.5,0.2)
    /// Weekday label to day number.
    public var labelGap = SheetToken(0.45,0.3)
    /// Baseline to baseline of two day lines in a vertical strip.
    public var linePitch = SheetToken(2.2,1.7)
    /// Entry lines: cap in u and baseline pitch in entry caps.
    public var entryCap = 0.62
    public var entryPitch = SheetToken(2.0,1.6)
    /// Gap between the date column and the entries of a folio.
    public var columnGap = SheetToken(1.6,1.0)
    /// Share of the content width the date column of a folio takes at least.
    public var dateColumnShare = 0.34
    public var fieldStyle = DayWeekFieldStyle.rule
    /// Room for up to three marks per day.
    public var markReserve = false
    /// The free eighth field of a 4 + 3 grid, labelled „Notizen“.
    public var notesField = true
    /// Writing lines in free areas; nil = print only.
    public var ruledNotes: Bool?
    /// Image zones: a band (all views, week bands 5:1–7:1) or a side image (day card only).
    public var decoration = SheetDecoration()
    public var verticalAlignment = SheetVerticalAlignment.top
    /// Next preset of the fallback chain, suggested on a bottleneck.
    public var fallback: String?

    public init(id: String,view: DayWeekSheetView) { self.id = id; self.view = view }

    public func decorated(_ decoration: SheetDecoration) -> Self { var copy = self; copy.decoration = decoration; return copy }

    public static let dayCard: Self = {
        var p = Self(id:"day-card",view:.dayCard)
        p.weekdayForms = [.wide,.short]
        p.verticalAlignment = .optical
        return p
    }()
    public static let dayFolio: Self = {
        var p = Self(id:"day-folio",view:.dayFolio)
        p.weekdayForms = [.wide,.short]
        p.cardAlignment = .leading
        return p
    }()
    public static let weekStrip: Self = {
        var p = Self(id:"week-strip",view:.weekStrip)
        p.fieldStyle = .surface
        return p
    }()
    public static let weekGrid: Self = {
        var p = Self(id:"week-grid",view:.weekGrid)
        // A planner field is room to write: at least 6 u wide.
        p.cellWidth = SheetToken(8.0,6.0)
        p.fallback = "week-strip"
        return p
    }()
    public static let all: [Self] = [.dayCard,.dayFolio,.weekStrip,.weekGrid]
    public static func named(_ id: String) -> Self? { all.first { $0.id == id } }
}

/// Placed geometry of a day or week sheet, in pt from the top left. The
/// layout places every text with its face, size and tone; the renderer
/// draws them in the theme.
public struct DayWeekSheetGeometry: Equatable, Sendable {
    public enum Tone: String, Sendable { case ink, muted, warm }
    public struct Text: Equatable, Sendable {
        public let value: String
        public let x, baseline, fontSize: Double
        public let face: String
        public let tone: Tone
        public let role: ComponentRole
        public let anchor: CivilDate?
        public let label: String?
    }
    public struct Mark: Equatable, Sendable {
        public let mark: AnnotationMark
        public let date: CivilDate
        public let cx, cy, r: Double
    }
    public struct Field: Equatable, Sendable {
        public let rect: Rect
        /// The day of the field; nil for the notes field.
        public let day: CivilDate?
    }
    public let size: Size
    public let u: Double
    public let arrangement: DayWeekArrangement
    public let faces: SheetTypefaces
    public let fieldStyle: DayWeekFieldStyle
    public let texts: [Text]
    /// Hairlines: zero height (horizontal) or zero width (vertical).
    public let rules: [Rect]
    public let fields: [Field]
    public let marks: [Mark]
    /// Writing lines of free areas (print).
    public let noteLines: [Rect]
    public let image: MonthSheetGeometry.ImageZone?
}

/// Configuration of one trial: compression t and the stage-3 steps taken.
struct DayWeekTrial: Equatable {
    var arrangement: DayWeekArrangement
    var t = 0.0
    var weekdayStep = 0, titleStep = 0, decorationStep = 0
    var smallNumber = false
}

/// Result of one trial at u: whether it fits, and the placed items.
struct DayWeekPlan {
    var needW = 0.0, availW = 0.0, needH = 0.0, availH = 0.0
    var titleW = 0.0, titleAvail = Double.infinity
    var fits: Bool { needW <= availW+1e-9 && needH <= availH+1e-9 && titleW <= titleAvail+1e-9 && availW > 0 && availH > 0 }
    var texts: [DayWeekSheetGeometry.Text] = []
    var rules: [Rect] = []
    var fields: [DayWeekSheetGeometry.Field] = []
    var marks: [DayWeekSheetGeometry.Mark] = []
    var noteLines: [Rect] = []
    var image: MonthSheetGeometry.ImageZone?
    static func refused(height: Bool) -> Self {
        var p = Self(); p.availW = 1; p.availH = 1; if height { p.needH = 2 } else { p.needW = 2 }; return p
    }
}

/// Measured widths per cap height, cached: a solve runs many trials.
final class DayWeekMetrics {
    let measurer: any SheetTextMeasurer
    let faces: SheetTypefaces
    var caps: [String: Double] = [:]
    var widths: [String: Double] = [:]
    init(faces: SheetTypefaces,measurer: any SheetTextMeasurer) throws {
        self.faces = faces; self.measurer = measurer
        for face in faces.all {
            let c = try measurer.capHeightPerEm(fontFamily:face)
            guard c.isFinite, c > 0.2, c < 1.5 else { throw GraphicsError.invalidText }
            caps[face] = c
        }
    }
    /// Width of `s` in `face` at cap height 1.
    func w(_ s: String,_ face: String) throws -> Double {
        let key = face+"\u{1}"+s
        if let v = widths[key] { return v }
        let m = try measurer.measure(s,style:TextStyle(fontFamily:face,size:100,color:"#000000"))
        guard m.width.isFinite, m.width >= 0 else { throw GraphicsError.invalidText }
        let v = m.width/100/caps[face]!
        widths[key] = v
        return v
    }
    func size(_ face: String,cap: Double) -> Double { cap/caps[face]! }
}

struct DayWeekSolver {
    let sheet: SheetDayWeek
    let preset: DayWeekSheetPreset
    let content: DayWeekSheetContent
    let legibility: SheetLegibility
    let metrics: DayWeekMetrics
    let size: Size
    let print: Bool

    var faces: SheetTypefaces { metrics.faces }
    var ruled: Bool { preset.ruledNotes ?? print }
    var titleSteps: Int { sheet.isWeek ? 2 : 1 }
    var bandRatios: [Double] {
        guard let band = preset.decoration.band else { return [] }
        return [band.ratio]+band.ratios.filter { $0 > band.ratio+1e-9 }.sorted()
    }
    var decorationSteps: Int {
        if preset.decoration.band != nil { return bandRatios.count-1 }
        return preset.decoration.side != nil ? 1 : 0
    }
    var hasNumberStep: Bool { preset.view == .dayCard || preset.view == .dayFolio }

    // MARK: Shared pieces

    func labelCap(_ u: Double) -> Double { max(preset.labelCap*u,legibility.weekdayFloor) }
    func entryCap(_ u: Double) -> Double { max(preset.entryCap*u,legibility.weekNumberFloor) }
    func weekdayForm(_ c: DayWeekTrial) -> WeekdaySymbolForm { preset.weekdayForms[min(c.weekdayStep,preset.weekdayForms.count-1)] }
    func weekdayFace(_ form: WeekdaySymbolForm) -> String { form == .wide ? faces.weekdayWide : faces.weekday }
    func warm(_ day: SheetDayWeek.Day) -> Bool { content.holidays[day.date] != nil || content.emphasizedWeekdays.contains(day.weekday) }
    func text(_ value: String,_ x: Double,_ baseline: Double,cap: Double,face: String,tone: DayWeekSheetGeometry.Tone,
              role: ComponentRole,anchor: CivilDate? = nil,label: String? = nil) -> DayWeekSheetGeometry.Text {
        .init(value:value,x:x,baseline:baseline,fontSize:metrics.size(face,cap:cap),face:face,tone:tone,role:role,
              anchor:anchor,label:label)
    }
    func dayName(_ d: SheetDayWeek.Day) -> String {
        "\(d.wide), \(d.number). \(d.monthName) \(d.year)" + (content.holidays[d.date].map { ": " + $0.joined(separator:", ") } ?? "")
    }
    func marksWidth(_ n: Int,_ u: Double) -> Double { n == 0 ? 0 : Double(n)*0.4*u+Double(n-1)*0.25*u }
    func placeMarks(_ date: CivilDate,x: Double,cy: Double,u: Double,centred: Bool,into plan: inout DayWeekPlan) {
        guard let row = content.marks[date] else { return }
        let r = 0.2*u, step = 2*r+0.25*u
        let x0 = centred ? x-marksWidth(row.count,u)/2+r : x+r
        for (i,mark) in row.enumerated() { plan.marks.append(.init(mark:mark,date:date,cx:x0+Double(i)*step,cy:cy,r:r)) }
    }

    /// Entry lines of a day: (width need at cap 1 incl. time column, time column width, line count).
    func entryMeasure(_ date: CivilDate) throws -> (width: Double,time: Double,lines: Int) {
        let lines = content.entries[date] ?? []
        let time = try lines.compactMap(\.time).map { try metrics.w($0,faces.weekNumber) }.max() ?? 0
        let text = try lines.map { try metrics.w($0.text,faces.weekNumber) }.max() ?? 0
        return (time > 0 ? time+0.8+text : text,time,lines.count)
    }
    func placeEntries(_ date: CivilDate,x: Double,firstBaseline: Double,ec: Double,pitch: Double,timeColumn: Double,
                      into plan: inout DayWeekPlan) throws {
        for (i,entry) in (content.entries[date] ?? []).enumerated() {
            let b = firstBaseline+Double(i)*pitch
            if let time = entry.time {
                let tw = try metrics.w(time,faces.weekNumber)*ec
                plan.texts.append(text(time,x+timeColumn*ec-tw,b,cap:ec,face:faces.weekNumber,tone:.muted,role:.contentBody,anchor:date))
            }
            let tx = timeColumn > 0 ? x+(timeColumn+0.8)*ec : x
            plan.texts.append(text(entry.text,tx,b,cap:ec,face:faces.weekNumber,tone:.ink,role:.contentBody,anchor:date))
        }
    }

    /// Writing lines from `top` to `bottom` across `x…x+width` at the entry pitch.
    func rule(x: Double,width: Double,top: Double,bottom: Double,pitch: Double,into plan: inout DayWeekPlan) {
        guard ruled, pitch > 0, width > 0 else { return }
        var y = top+pitch
        while y <= bottom-0.25*pitch { plan.noteLines.append(Rect(x:x,y:y,width:width,height:0)); y += pitch }
    }

    /// Week title row: range title and „KW 51“ (lighter), left on the block.
    func titleRow(_ u: Double,_ c: DayWeekTrial) throws -> (cap: Double,width: Double,lead: Double) {
        let tc = (c.titleStep > 0 ? preset.titleCap.minimum : preset.titleCap.ideal)*u
        var w = try metrics.w(sheet.titles[min(c.titleStep,2)],faces.title)
        var lead = w
        if let label = sheet.weekLabel {
            lead = w+0.7
            w = lead+(try metrics.w(label,faces.titleYear))
        }
        return (tc,w*tc,lead*tc)
    }
    func placeTitle(_ u: Double,_ c: DayWeekTrial,x: Double,top: Double,into plan: inout DayWeekPlan) throws {
        let (tc,_,lead) = try titleRow(u,c)
        plan.texts.append(text(sheet.titles[min(c.titleStep,2)],x,top+tc,cap:tc,face:faces.title,tone:.ink,role:.periodTitle,
                               label:sheet.titles[0]))
        if let label = sheet.weekLabel {
            plan.texts.append(text(label,x+lead,top+tc,cap:tc,face:faces.titleYear,tone:.muted,role:.weekIdentity,
                                   anchor:sheet.isoWeek,label:sheet.weekAccessibleName))
        }
    }

    // MARK: Day card block (card and folio date column)

    struct Card { var width, height: Double }

    func card(_ u: Double,_ c: DayWeekTrial,place origin: (x: Double,y: Double,width: Double)?,
              alignment: SheetHorizontalAlignment,into plan: inout DayWeekPlan) throws -> Card {
        let p = preset, t = c.t, d = sheet.days[0]
        let wc = max(p.cardWeekdayCap*u,legibility.weekdayFloor)
        let n = (c.smallNumber ? p.bigNumber.minimum : p.bigNumber.ideal)*u
        let mc = max(p.monthCap*u,legibility.weekdayFloor), ec = entryCap(u)
        let g1 = p.weekdayToNumber.at(t)*u, g2 = p.numberToMonth.at(t)*u, g3 = p.monthToHoliday.at(t)*u
        let form = weekdayForm(c), label = d.weekdayLabel(form), wface = weekdayFace(form)
        let name = c.titleStep > 0 ? d.monthAbbreviation : d.monthName
        let weekdayW = try metrics.w(label,wface)*wc
        let numberW = try metrics.w(String(d.number),faces.day)*n
        let nameLead = try metrics.w(name+" ",faces.title)*mc
        let monthW = nameLead+(try metrics.w(d.year,faces.titleYear))*mc
        let holidays = content.holidays[d.date] ?? []
        let hp = 1.7*ec
        let holidayW = try holidays.map { try metrics.w($0,faces.weekHeading)*ec }.max() ?? 0
        let markCount = content.marks[d.date]?.count ?? 0
        let width = max(weekdayW,numberW,monthW,holidayW,marksWidth(markCount,u))
        var height = wc+g1+n+g2+mc
        if !holidays.isEmpty { height += g3+ec+Double(holidays.count-1)*hp }
        if markCount > 0 { height += g3+0.4*u }
        if let o = origin {
            func x(_ w: Double) -> Double { alignment == .center ? o.x+(o.width-w)/2 : o.x }
            let tone: DayWeekSheetGeometry.Tone = warm(d) ? .warm : .muted
            var b = o.y+wc
            plan.texts.append(text(label,x(weekdayW),b,cap:wc,face:wface,tone:tone,role:.weekdayLabel,anchor:d.date,label:d.wide))
            b += g1+n
            plan.texts.append(text(String(d.number),x(numberW),b,cap:n,face:faces.day,tone:warm(d) ? .warm : .ink,
                                   role:.dayNumber,anchor:d.date,label:dayName(d)))
            b += g2+mc
            plan.texts.append(text(name,x(monthW),b,cap:mc,face:faces.title,tone:.ink,role:.periodTitle,label:"\(d.monthName) \(d.year)"))
            plan.texts.append(text(d.year,x(monthW)+nameLead,b,cap:mc,face:faces.titleYear,tone:.muted,role:.periodTitle))
            for (i,h) in holidays.enumerated() {
                let hb = b+g3+ec+Double(i)*hp
                plan.texts.append(text(h,x(try metrics.w(h,faces.weekHeading)*ec),hb,cap:ec,face:faces.weekHeading,tone:.warm,
                                       role:.contentBody,anchor:d.date))
            }
            if !holidays.isEmpty { b += g3+ec+Double(holidays.count-1)*hp }
            if markCount > 0 {
                placeMarks(d.date,x:alignment == .center ? o.x+o.width/2 : o.x,cy:b+g3+0.2*u,u:u,centred:alignment == .center,into:&plan)
            }
        }
        return Card(width:width,height:height)
    }

    // MARK: One trial

    func plan(u: Double,_ c: DayWeekTrial,place: Bool) throws -> DayWeekPlan {
        let p = preset
        var out = DayWeekPlan()
        let margin = p.margin.at(c.t)*u
        var x0 = margin, y0 = margin, W = size.width-2*margin, H = size.height-2*margin
        guard W > 0, H > 0 else { return .refused(height:H <= 0) }
        // Image zones (§5.2): a band across the content width, or a side image beside a card.
        if let band = p.decoration.band {
            let ratio = bandRatios[min(c.decorationStep,bandRatios.count-1)]
            let bh = W/ratio, gap = p.decoration.imageGap.at(c.t)*u
            guard bh <= min(band.maxShare,print ? 0.42 : 1)*H+1e-9 else { return .refused(height:true) }
            out.image = .init(kind:.band,rect:Rect(x:x0,y:y0,width:W,height:bh),ratio:ratio,density:band.density)
            y0 += bh+gap; H -= bh+gap
        } else if let side = p.decoration.side, p.view == .dayCard {
            let share = c.decorationStep > 0 ? side.minShare : side.maxShare
            let sw = share*W, sh = sw/side.ratio, gap = side.gap*u*(1-0.4*c.t)
            guard sh <= H+1e-9 else { return .refused(height:true) }
            let x = side.edge == .left ? x0 : x0+W-sw
            out.image = .init(kind:.side,rect:Rect(x:x,y:y0+(H-sh)/2,width:sw,height:sh),ratio:side.ratio,density:side.density)
            W -= sw+gap
            if side.edge == .left { x0 += sw+gap }
        }
        guard W > 0, H > 0 else { return .refused(height:H <= 0) }
        out.availW = W; out.availH = H
        switch c.arrangement {
        case .card, .auto:
            let need = try card(u,c,place:nil,alignment:p.cardAlignment,into:&out)
            out.needW = need.width; out.needH = need.height
            if place, out.fits {
                _ = try card(u,c,place:(x0,y0+(H-need.height)*p.verticalAlignment.share,W),alignment:p.cardAlignment,into:&out)
            }
        case .beside, .stacked:
            try folio(u,c,x0:x0,y0:y0,W:W,H:H,place:place,into:&out)
        case .horizontal:
            try stripRow(u,c,x0:x0,y0:y0,W:W,H:H,place:place,into:&out)
        case .vertical:
            try stripList(u,c,x0:x0,y0:y0,W:W,H:H,place:place,into:&out)
        case .sevenColumns, .fourThree:
            try grid(u,c,x0:x0,y0:y0,W:W,H:H,place:place,into:&out)
        }
        return out
    }

    // MARK: Folio (E2 §3.2)

    func folio(_ u: Double,_ c: DayWeekTrial,x0: Double,y0: Double,W: Double,H: Double,place: Bool,
               into out: inout DayWeekPlan) throws {
        let p = preset, d = sheet.days[0], ec = entryCap(u), pitch = p.entryPitch.at(c.t)*ec
        let gap = p.columnGap.at(c.t)*u
        let cardNeed = try card(u,c,place:nil,alignment:.leading,into:&out)
        let (ew,time,lines) = try entryMeasure(d.date)
        let entriesW = ew*ec, entriesH = lines > 0 ? ec+Double(lines-1)*pitch : 0
        if c.arrangement == .beside {
            let left = max(p.dateColumnShare*W,cardNeed.width)
            out.needW = left+gap+entriesW; out.needH = max(cardNeed.height,entriesH)
            // The entries column must keep room to write: at least the cell width.
            out.needW = max(out.needW,left+gap+p.cellWidth.at(c.t)*u*2)
            guard place, out.fits else { return }
            let top = y0+(H-out.needH)*p.verticalAlignment.share
            _ = try card(u,c,place:(x0,top,left),alignment:.leading,into:&out)
            out.rules.append(Rect(x:x0+left+gap/2,y:y0,width:0,height:H))
            let ex = x0+left+gap
            try placeEntries(d.date,x:ex,firstBaseline:top+ec,ec:ec,pitch:pitch,timeColumn:time,into:&out)
            rule(x:ex,width:x0+W-ex,top:top+entriesH+(lines > 0 ? 0.5*pitch : -pitch+ec),bottom:y0+H,pitch:pitch,into:&out)
        } else {
            out.needW = max(cardNeed.width,entriesW)
            out.needH = cardNeed.height+2*gap+entriesH
            guard place, out.fits else { return }
            let top = y0+(H-out.needH)*p.verticalAlignment.share
            _ = try card(u,c,place:(x0,top,W),alignment:.leading,into:&out)
            let ry = top+cardNeed.height+gap
            out.rules.append(Rect(x:x0,y:ry,width:W,height:0))
            try placeEntries(d.date,x:x0,firstBaseline:ry+gap+ec,ec:ec,pitch:pitch,timeColumn:time,into:&out)
            rule(x:x0,width:W,top:ry+gap+entriesH+(lines > 0 ? 0.5*pitch : -pitch+ec),bottom:y0+H,pitch:pitch,into:&out)
        }
    }

    // MARK: Week strip, horizontal (E2 §3.3)

    func stripRow(_ u: Double,_ c: DayWeekTrial,x0: Double,y0: Double,W: Double,H: Double,place: Bool,
                  into out: inout DayWeekPlan) throws {
        let p = preset, t = c.t
        let (tc,titleW,_) = try titleRow(u,c)
        let tg = p.titleGap.at(t)*u, lc = labelCap(u), pad = p.padding.at(t)*u, gap = p.gap.at(t)*u
        let lg = p.labelGap.at(t)*u, ec = entryCap(u)
        let form = weekdayForm(c), face = weekdayFace(form)
        let labelW = try sheet.days.map { try metrics.w($0.weekdayLabel(form),face) }.max()!*lc
        let numberW = try sheet.days.map { try metrics.w(String($0.number),faces.day) }.max()!*u
        let marks = p.markReserve ? 0.75*u : 0
        let fieldNeed = max(p.cellWidth.at(t)*u,labelW+2*pad,numberW+2*pad,marksWidth(3,u)*(p.markReserve ? 1 : 0)+2*pad)
        let fieldW = (W-6*gap)/7
        let fieldH = 2*pad+lc+lg+u+marks
        // Holiday names below the row, wrapped at the content width: „24 Heiligabend“.
        let legend = sheet.days.flatMap { d in (content.holidays[d.date] ?? []).map { (d.date,"\(d.number) \($0)") } }
        var lines: [[(CivilDate,String,Double)]] = []
        var used = 0.0
        for (date,value) in legend {
            let w = try metrics.w(value,faces.weekNumber)*ec
            if lines.isEmpty || used+1.6*ec+w > W { lines.append([]); used = 0 } else { used += 1.6*ec }
            lines[lines.count-1].append((date,value,w)); used += w
        }
        let legendW = lines.flatMap { $0 }.map(\.2).max() ?? 0
        let legendH = lines.isEmpty ? 0 : 0.6*tg+ec+Double(lines.count-1)*1.7*ec
        out.needW = max(7*fieldNeed+6*gap,legendW); out.availW = W
        out.titleW = titleW; out.titleAvail = W
        out.needH = tc+tg+fieldH+legendH
        guard place, out.fits else { return }
        let top = y0+(H-out.needH)*p.verticalAlignment.share
        try placeTitle(u,c,x:x0,top:top,into:&out)
        let fy = top+tc+tg
        for (i,d) in sheet.days.enumerated() {
            let r = Rect(x:x0+Double(i)*(fieldW+gap),y:fy,width:fieldW,height:fieldH)
            out.fields.append(.init(rect:r,day:d.date))
            let label = d.weekdayLabel(form)
            let lw = try metrics.w(label,face)*lc
            out.texts.append(text(label,r.x+(fieldW-lw)/2,fy+pad+lc,cap:lc,face:face,tone:warm(d) ? .warm : .muted,
                                  role:.weekdayLabel,anchor:d.date,label:d.wide))
            let nw = try metrics.w(String(d.number),faces.day)*u
            let nb = fy+pad+lc+lg+u
            out.texts.append(text(String(d.number),r.x+(fieldW-nw)/2,nb,cap:u,face:faces.day,tone:warm(d) ? .warm : .ink,
                                  role:.dayNumber,anchor:d.date,label:dayName(d)))
            placeMarks(d.date,x:r.x+fieldW/2,cy:nb+0.25*u+0.375*u,u:u,centred:true,into:&out)
        }
        for (k,line) in lines.enumerated() {
            var x = x0
            let b = fy+fieldH+0.6*tg+ec+Double(k)*1.7*ec
            for (date,value,w) in line {
                out.texts.append(text(value,x,b,cap:ec,face:faces.weekNumber,tone:.muted,role:.contentBody,anchor:date))
                x += w+1.6*ec
            }
        }
    }

    // MARK: Week strip, vertical: seven lines down, entries below each day

    func stripList(_ u: Double,_ c: DayWeekTrial,x0: Double,y0: Double,W: Double,H: Double,place: Bool,
                   into out: inout DayWeekPlan) throws {
        let p = preset, t = c.t
        let (tc,titleW,_) = try titleRow(u,c)
        let tg = p.titleGap.at(t)*u, lc = labelCap(u), ec = entryCap(u)
        let lg = p.labelGap.at(t)*u*1.2, pitch = p.linePitch.at(t)*u, ep = p.entryPitch.at(t)*ec
        let form = weekdayForm(c), face = weekdayFace(form)
        let numberW = try sheet.days.map { try metrics.w(String($0.number),faces.day) }.max()!*u
        let labelW = try sheet.days.map { try metrics.w($0.weekdayLabel(form),face) }.max()!*lc
        let markW = p.markReserve ? 0.3*u+marksWidth(3,u) : 0
        var need = 0.0, height = u
        var timeColumn = 0.0
        for d in sheet.days { timeColumn = max(timeColumn,try entryMeasure(d.date).time) }
        for (i,d) in sheet.days.enumerated() {
            let names = (content.holidays[d.date] ?? []).joined(separator:", ")
            let nameW = names.isEmpty ? 0 : 0.6*u+(try metrics.w(names,faces.weekNumber))*ec
            let entries = content.entries[d.date] ?? []
            let lines = entries.count
            let textW = try entries.map { try metrics.w($0.text,faces.weekNumber) }.max() ?? 0
            let entryW = lines == 0 ? 0 : ((timeColumn > 0 ? timeColumn+0.8 : 0)+textW)*ec
            need = max(need,labelW+markW+nameW,entryW)
            if i > 0 { height += pitch }
            height += Double(lines)*ep
        }
        out.needW = numberW+lg+need; out.titleW = titleW; out.titleAvail = W
        out.needH = tc+tg+height
        guard place, out.fits else { return }
        let top = y0+(H-out.needH)*p.verticalAlignment.share
        try placeTitle(u,c,x:x0,top:top,into:&out)
        var b = top+tc+tg+u
        let labelX = x0+numberW+lg
        for (i,d) in sheet.days.enumerated() {
            if i > 0 {
                let previousBottom = b+0.3*u
                b += pitch
                out.rules.append(Rect(x:x0,y:(previousBottom+b-u)/2,width:W,height:0))
            }
            let nw = try metrics.w(String(d.number),faces.day)*u
            out.texts.append(text(String(d.number),x0+numberW-nw,b,cap:u,face:faces.day,tone:warm(d) ? .warm : .ink,
                                  role:.dayNumber,anchor:d.date,label:dayName(d)))
            let label = d.weekdayLabel(form)
            out.texts.append(text(label,labelX,b,cap:lc,face:face,tone:warm(d) ? .warm : .muted,role:.weekdayLabel,
                                  anchor:d.date,label:d.wide))
            var x = labelX+(try metrics.w(label,face))*lc+0.3*u
            if let row = content.marks[d.date] {
                placeMarks(d.date,x:x,cy:b-u/2,u:u,centred:false,into:&out)
                x += marksWidth(row.count,u)
            }
            if let names = content.holidays[d.date] {
                out.texts.append(text(names.joined(separator:", "),max(x+0.3*u,labelX+labelW+markW+0.6*u),b,cap:ec,
                                      face:faces.weekNumber,tone:.muted,role:.contentBody,anchor:d.date))
            }
            let lines = content.entries[d.date]?.count ?? 0
            if lines > 0 {
                try placeEntries(d.date,x:labelX,firstBaseline:b+ep,ec:ec,pitch:ep,timeColumn:timeColumn,into:&out)
                b += Double(lines)*ep
            }
        }
    }

    // MARK: Week grid (E2 §3.4)

    func grid(_ u: Double,_ c: DayWeekTrial,x0: Double,y0: Double,W: Double,H: Double,place: Bool,
              into out: inout DayWeekPlan) throws {
        let p = preset, t = c.t
        let (tc,titleW,_) = try titleRow(u,c)
        let tg = p.titleGap.at(t)*u, lc = labelCap(u), ec = entryCap(u), pad = p.padding.at(t)*u
        let gap = p.gap.at(t)*u, lg = p.labelGap.at(t)*u*1.2, ep = p.entryPitch.at(t)*ec
        let form = weekdayForm(c), face = weekdayFace(form)
        let fourThree = c.arrangement == .fourThree
        let columns = fourThree ? 4 : 7, rows = fourThree ? 2 : 1
        var timeColumn = 0.0
        for d in sheet.days { timeColumn = max(timeColumn,try entryMeasure(d.date).time) }
        var fieldW = p.cellWidth.at(t)*u, fieldH = p.cellHeight.at(t)*u
        for d in sheet.days {
            let header = (try metrics.w(String(d.number),faces.day))*u+lg+(try metrics.w(d.weekdayLabel(form),face))*lc
                + (content.marks[d.date].map { 0.3*u+marksWidth($0.count,u) } ?? 0)
            let holidays = content.holidays[d.date] ?? []
            let holidayW = try holidays.map { try metrics.w($0,faces.weekHeading)*ec }.max() ?? 0
            let entries = content.entries[d.date] ?? []
            let textW = try entries.map { try metrics.w($0.text,faces.weekNumber) }.max() ?? 0
            let entryW = entries.isEmpty ? 0 : (timeColumn > 0 ? timeColumn+0.8 : 0)*ec+textW*ec
            fieldW = max(fieldW,2*pad+max(header,holidayW,entryW))
            let lines = holidays.count+entries.count
            fieldH = max(fieldH,2*pad+u+(lines > 0 ? 0.7*u+ec+Double(lines-1)*ep : 0))
        }
        if fourThree, p.notesField { fieldW = max(fieldW,2*pad+(try metrics.w(sheet.notesWord,faces.weekHeading))*lc) }
        let availW = (W-Double(columns-1)*gap)/Double(columns)
        let availH = (H-tc-tg-Double(rows-1)*gap)/Double(rows)
        out.needW = Double(columns)*fieldW+Double(columns-1)*gap
        out.needH = tc+tg+Double(rows)*fieldH+Double(rows-1)*gap
        out.titleW = titleW; out.titleAvail = W
        guard place, out.fits else { return }
        // Fields fill the sheet: the rest of the height is room to write.
        try placeTitle(u,c,x:x0,top:y0,into:&out)
        let gy = y0+tc+tg
        for slot in 0..<(rows*columns) {
            let r = Rect(x:x0+Double(slot%columns)*(availW+gap),y:gy+Double(slot/columns)*(availH+gap),width:availW,height:availH)
            guard slot < 7 else {
                guard p.notesField else { continue }
                out.fields.append(.init(rect:r,day:nil))
                out.texts.append(text(sheet.notesWord,r.x+pad,r.y+pad+u,cap:lc,face:faces.weekHeading,tone:.muted,role:.contentBody))
                rule(x:r.x+pad,width:r.width-2*pad,top:r.y+pad+u+0.7*u+ec-ep,bottom:r.y+r.height-pad,pitch:ep,into:&out)
                continue
            }
            let d = sheet.days[slot]
            out.fields.append(.init(rect:r,day:d.date))
            let b = r.y+pad+u
            out.texts.append(text(String(d.number),r.x+pad,b,cap:u,face:faces.day,tone:warm(d) ? .warm : .ink,
                                  role:.dayNumber,anchor:d.date,label:dayName(d)))
            let lx = r.x+pad+(try metrics.w(String(d.number),faces.day))*u+lg
            let label = d.weekdayLabel(form)
            out.texts.append(text(label,lx,b,cap:lc,face:face,tone:warm(d) ? .warm : .muted,role:.weekdayLabel,
                                  anchor:d.date,label:d.wide))
            placeMarks(d.date,x:lx+(try metrics.w(label,face))*lc+0.3*u,cy:b-lc/2,u:u,centred:false,into:&out)
            var lb = b+0.7*u+ec
            for h in content.holidays[d.date] ?? [] {
                out.texts.append(text(h,r.x+pad,lb,cap:ec,face:faces.weekHeading,tone:.warm,role:.contentBody,anchor:d.date))
                lb += ep
            }
            try placeEntries(d.date,x:r.x+pad,firstBaseline:lb,ec:ec,pitch:ep,timeColumn:timeColumn,into:&out)
            lb += Double(content.entries[d.date]?.count ?? 0)*ep
            rule(x:r.x+pad,width:r.width-2*pad,top:lb-ep+0.5*ep,bottom:r.y+r.height-pad,pitch:ep,into:&out)
        }
    }

    // MARK: Ladder

    func uStar(_ c: DayWeekTrial) throws -> Double {
        var lo = 0.2, hi = legibility.uMax*1.0001
        func fits(_ u: Double) throws -> Bool { try plan(u:u,c,place:false).fits }
        if !(try fits(lo)) {
            var found: Double?
            for k in 1...64 { let v = lo+(hi-lo)*Double(k)/64; if try fits(v) { found = v; break } }
            guard let first = found else { return 0 }
            lo = first
        }
        if try fits(hi) { return hi }
        for _ in 0..<40 {
            let mid = (lo+hi)/2
            if try fits(mid) { lo = mid } else { hi = mid }
        }
        return lo
    }

    struct Candidate {
        let trial: DayWeekTrial
        let u, uStar: Double
        let stage: Int
        let reserved: [SheetReservedArea]
    }

    /// Stage ladder of one arrangement (E2 §4.3): 0, 1, 3a–3d one notch at a time, 4.
    func candidate(_ arrangement: DayWeekArrangement,maxStage: Int,trace: inout [SheetLayoutReport.Step]) throws -> Candidate? {
        let ideal = legibility.uIdeal, name = arrangement.rawValue
        var c = DayWeekTrial(arrangement:arrangement)
        let u0 = try uStar(c)
        trace.append(.init(stage:"\(name): 0",uStar:u0))
        if u0 >= ideal { return Candidate(trial:c,u:min(u0,legibility.uMax),uStar:u0,stage:0,reserved:[]) }
        guard maxStage >= 1 else { return nil }
        c.t = 1
        let u1 = try uStar(c)
        trace.append(.init(stage:"\(name): 1",uStar:u1))
        if u1 >= ideal {
            var lo = 0.0, hi = 1.0
            for _ in 0..<20 {
                let mid = (lo+hi)/2
                var m = c; m.t = mid
                if try uStar(m) >= ideal { hi = mid } else { lo = mid }
            }
            c.t = hi
            return Candidate(trial:c,u:ideal,uStar:u1,stage:1,reserved:[])
        }
        var best = (u:u1,trial:c)
        var reserved: [SheetReservedArea] = []
        if maxStage >= 3 {
            // Stage 3 gives way only where needed: the fewest notches first, then the
            // E2 order 3a weekdays, 3b title, 3c image, 3d day number (one notch each).
            let ranges = [preset.weekdayForms.count-1,titleSteps,decorationSteps,hasNumberStep ? 1 : 0]
            var combos: [[Int]] = [[]]
            for r in ranges { combos = combos.flatMap { base in (0...r).map { base+[$0] } } }
            combos.removeFirst()
            combos.sort { a,b in
                let na = a.reduce(0,+), nb = b.reduce(0,+)
                return na != nb ? na < nb : a.reversed().lexicographicallyPrecedes(b.reversed())
            }
            let areas: [SheetReservedArea] = [.weekdays,.title,.decoration,.dayNumber]
            for combo in combos {
                var m = c
                m.weekdayStep = combo[0]; m.titleStep = combo[1]; m.decorationStep = combo[2]; m.smallNumber = combo[3] > 0
                let used = zip(areas,combo).filter { $0.1 > 0 }.map(\.0)
                let v = try uStar(m)
                if v >= ideal {
                    trace.append(.init(stage:"\(name): 3:"+used.map(\.rawValue).joined(separator:"+"),uStar:v))
                    return Candidate(trial:m,u:ideal,uStar:v,stage:3,reserved:used)
                }
                if v > best.u+1e-9 { best = (v,m); reserved = used }
            }
            trace.append(.init(stage:"\(name): 3",uStar:best.u))
        }
        guard maxStage >= 4, best.u >= legibility.uMin else { return nil }
        return Candidate(trial:best.trial,u:best.u,uStar:best.u,stage:4,reserved:reserved)
    }

    func solve(fitting: SheetFitting) throws -> (DayWeekSheetGeometry,SheetLayoutReport) {
        guard [size.width,size.height].allSatisfy({ $0.isFinite && $0 > 0 && $0 <= 20_000 }) else { throw SheetLayoutError.invalidRequest }
        let entries = !content.entries.isEmpty
        var options = DayWeekArrangement.candidates(preset.view,print:print,entries:entries)
        if preset.arrangement != .auto {
            guard options.contains(preset.arrangement) || (preset.view == .weekStrip && preset.arrangement == .horizontal && entries)
            else { throw SheetLayoutError.invalidRequest }
            // Entries never go silently: a horizontal strip cannot carry them.
            if preset.arrangement == .horizontal, entries { throw GraphicsError.unsupportedMode }
            options = [preset.arrangement]
        }
        var trace: [SheetLayoutReport.Step] = []
        var found: [(Int,Candidate)] = []
        for (i,option) in options.enumerated() {
            if let c = try candidate(option,maxStage:fitting.maxStage,trace:&trace) { found.append((i,c)) }
        }
        let pick = found.min { a,b in
            if a.1.stage != b.1.stage { return a.1.stage < b.1.stage }
            if a.1.stage == 4, abs(a.1.u-b.1.u) > 0.01*max(a.1.u,b.1.u) { return a.1.u > b.1.u }
            return a.0 < b.0
        }
        guard let (_,c) = pick else {
            // Bottleneck: the deficits of the preferred arrangement at u_min, fully compressed.
            var full = DayWeekTrial(arrangement:options[0]); full.t = 1
            full.weekdayStep = preset.weekdayForms.count-1; full.titleStep = titleSteps; full.decorationStep = decorationSteps
            full.smallNumber = hasNumberStep
            let d = try plan(u:legibility.uMin,full,place:false)
            var deficit: [SheetBinding: Double] = [:]
            if d.needW > d.availW { deficit[.width] = d.needW-d.availW }
            if d.needH > d.availH { deficit[.height] = d.needH-d.availH }
            if d.titleW > d.titleAvail { deficit[.title] = d.titleW-d.titleAvail }
            throw SheetLayoutError.doesNotFit(SheetLayoutReport(
                status:.bottleneck,stage:fitting.maxStage >= 4 ? 5 : fitting.maxStage+1,reserved:[],u:0,
                uStar:try uStar(full),trace:trace,binding:deficit.max { $0.value < $1.value }?.key,deficit:deficit,
                suggestion:preset.fallback,weekdayForm:preset.weekdayForms.last,titleAbbreviated:true))
        }
        let placed = try plan(u:c.u,c.trial,place:true)
        let geometry = DayWeekSheetGeometry(size:size,u:c.u,arrangement:c.trial.arrangement,faces:faces,fieldStyle:preset.fieldStyle,
                                            texts:placed.texts,rules:placed.rules,fields:placed.fields,marks:placed.marks,
                                            noteLines:placed.noteLines,image:placed.image)
        let status: SheetStatus = c.stage == 4 ? .reduced : (c.uStar >= legibility.uMax ? .surplus : .ok)
        let report = SheetLayoutReport(status:status,stage:c.stage,reserved:c.reserved,u:c.u,uStar:c.uStar,trace:trace,
                                       binding:nil,deficit:[:],suggestion:nil,weekdayForm:weekdayForm(c.trial),
                                       titleAbbreviated:c.trial.titleStep > 0)
        return (geometry,report)
    }
}

/// Solved day or week sheet: geometry, report, the days and the content it shows.
public struct DayWeekSheetLayout: Sendable {
    public let geometry: DayWeekSheetGeometry
    public let report: SheetLayoutReport
    public let sheet: SheetDayWeek
    public let preset: DayWeekSheetPreset
    public let content: DayWeekSheetContent

    public init(sheet: SheetDayWeek,preset: DayWeekSheetPreset,medium: SheetMedium,size: Size,
                content: DayWeekSheetContent = DayWeekSheetContent(),fitting: SheetFitting = .standard,
                faces: SheetTypefaces? = nil,measurer: any SheetTextMeasurer) throws {
        try self.init(sheet:sheet,preset:preset,medium:medium,width:.fixed(size.width),height:.fixed(size.height),
                      content:content,fitting:fitting,faces:faces,measurer:measurer)
    }

    /// Flexible mode as for month sheets (§3.4 of E1, E2 §5.1): fixed, range or content per axis.
    public init(sheet: SheetDayWeek,preset: DayWeekSheetPreset,medium: SheetMedium,width: SheetExtent,height: SheetExtent,
                content: DayWeekSheetContent = DayWeekSheetContent(),fitting: SheetFitting = .standard,
                faces: SheetTypefaces? = nil,measurer: any SheetTextMeasurer) throws {
        guard width.isValid, height.isValid, width != .content || height != .content else { throw SheetLayoutError.invalidRequest }
        guard sheet.isWeek == preset.view.isWeek else { throw SheetLayoutError.invalidRequest }
        guard preset.decoration.marker == nil, preset.decoration.frame == nil,
              preset.decoration.side == nil || preset.view == .dayCard,
              !preset.weekdayForms.isEmpty
        else { throw SheetLayoutError.invalidRequest }
        try content.validate(days:Set(sheet.days.map(\.date)))
        if !content.marks.isEmpty, preset.view != .dayCard, !preset.markReserve { throw GraphicsError.unsupportedMode }
        if !content.entries.isEmpty, preset.view == .dayCard { throw GraphicsError.unsupportedMode }
        let legibility = try SheetLegibility.of(medium,role:.month)
        let metrics = try DayWeekMetrics(faces:faces ?? .standard(for:medium),measurer:measurer)
        let print: Bool
        if case .print = medium { print = true } else { print = false }
        func solver(_ w: Double,_ h: Double) -> DayWeekSolver {
            DayWeekSolver(sheet:sheet,preset:preset,content:content,legibility:legibility,metrics:metrics,
                          size:Size(width:w,height:h),print:print)
        }
        var (w,h) = (width.ideal ?? 0,height.ideal ?? 0)
        if case .fixed = width, case .fixed = height {} else {
            (w,h) = SheetFlexibleExtent.size(width:width,height:height,uIdeal:legibility.uIdeal,
                attempt:{ try? solver($0,$1).solve(fitting:fitting).1 },
                binding:{ w,h in
                    do { _ = try solver(w,h).solve(fitting:.refuse) }
                    catch let SheetLayoutError.doesNotFit(r) { return r.binding ?? .width }
                    catch {}
                    return .width
                })
        }
        (geometry,report) = try solver(w,h).solve(fitting:fitting)
        self.sheet = sheet; self.preset = preset; self.content = content
    }

    /// Solve; on a bottleneck that suggests a fallback, follow the chain (week
    /// grid → vertical week strip with its entries) and return the first report
    /// with the result. The plain initializer still refuses (E2 §4.4).
    public static func resolve(sheet: SheetDayWeek,preset: DayWeekSheetPreset,medium: SheetMedium,size: Size,
                               content: DayWeekSheetContent = DayWeekSheetContent(),fitting: SheetFitting = .standard,
                               faces: SheetTypefaces? = nil,
                               measurer: any SheetTextMeasurer) throws -> (layout: DayWeekSheetLayout,bottleneck: SheetLayoutReport?) {
        do {
            return (try DayWeekSheetLayout(sheet:sheet,preset:preset,medium:medium,size:size,content:content,fitting:fitting,
                                           faces:faces,measurer:measurer),nil)
        } catch let SheetLayoutError.doesNotFit(first) {
            guard let next = first.suggestion.flatMap(DayWeekSheetPreset.named) else { throw SheetLayoutError.doesNotFit(first) }
            var successor = next
            successor.arrangement = .vertical
            successor.decoration = preset.decoration
            successor.markReserve = preset.markReserve
            successor.ruledNotes = preset.ruledNotes
            guard let layout = try? DayWeekSheetLayout(sheet:sheet,preset:successor,medium:medium,size:size,content:content,
                                                       fitting:fitting,faces:faces,measurer:measurer)
            else { throw SheetLayoutError.doesNotFit(first) }
            return (layout,first)
        }
    }
}
