import Foundation
import TemporalFoundation
import TemporalCore
import TemporalDesign

// TG10 — design system for month and year sheets (draft E1, 2026-12-18).
//
// One base unit u: the cap height (= figure height) of the day number in pt.
// Every cell, gap, role and zone is a multiple of u. The font size of a role
// follows from cap height / capHeight(family), so a family change keeps the
// visible heights stable; only advance widths act on the layout.

/// Cap height per em of a font stack. Measured by the font provider, never
/// estimated. Required because TG10 sizes every role by cap height.
public protocol CapHeightMeasuring: Sendable {
    func capHeightPerEm(fontFamily: String) throws -> Double
}

/// Measured text metrics plus cap heights: what a sheet layout needs.
public typealias SheetTextMeasurer = TextMeasurer & CapHeightMeasuring

/// Faces of the sheet roles, by Swift-Fonts face ID (`<family>/<weight>`).
/// The default is the standard sans of the font catalogue, Source Sans 3
/// (selector `sans.source`): day numbers Medium on screen, Regular in print;
/// weekday labels and the title SemiBold; week numbers and the title year
/// Regular (§6.1). Any runtime face of the catalogue can be swapped in.
public struct SheetTypefaces: Equatable, Sendable {
    public var day, weekday, weekdayWide, weekNumber, weekHeading, title, titleYear: String
    public init(day: String,weekday: String,weekdayWide: String,weekNumber: String,weekHeading: String,
                title: String,titleYear: String) {
        self.day = day; self.weekday = weekday; self.weekdayWide = weekdayWide; self.weekNumber = weekNumber
        self.weekHeading = weekHeading; self.title = title; self.titleYear = titleYear
    }
    public static func standard(for medium: SheetMedium) -> Self {
        let screen = medium == .screen
        return Self(day:screen ? "source-sans-3/medium" : "source-sans-3/regular",weekday:"source-sans-3/semibold",
                    weekdayWide:"source-sans-3/medium",weekNumber:"source-sans-3/regular",
                    weekHeading:"source-sans-3/semibold",title:"source-sans-3/semibold",titleYear:"source-sans-3/regular")
    }
    /// The faces of a theme: Inter in the rounded themes, else the standard faces.
    public static func standard(for medium: SheetMedium,theme: ThemeName) -> Self {
        standard(for:medium,fonts:theme.isRounded ? ThemeFonts(text:"inter/regular",medium:"inter/regular@500",display:"inter/regular@600") : nil)
    }
    /// The faces of `fonts`, or the standard faces without any.
    public static func standard(for medium: SheetMedium,fonts: ThemeFonts?) -> Self {
        guard let fonts else { return standard(for:medium) }
        return Self(day:medium == .screen ? fonts.medium : fonts.text,weekday:fonts.display,weekdayWide:fonts.medium,weekNumber:fonts.text,
                    weekHeading:fonts.display,title:fonts.display,titleYear:fonts.text)
    }
    public var all: Set<String> { [day,weekday,weekdayWide,weekNumber,weekHeading,title,titleYear] }
}

/// A value with an ideal, a minimum and (optionally) a maximum, in u.
public struct SheetToken: Equatable, Sendable {
    public let ideal, minimum, maximum: Double
    public init(_ ideal: Double,_ minimum: Double,_ maximum: Double? = nil) {
        self.ideal = ideal; self.minimum = minimum; self.maximum = maximum ?? ideal
    }
    /// Linear compression parameter t: 0 = ideal, 1 = minimum.
    func at(_ t: Double) -> Double { ideal + (minimum-ideal)*t }
}

/// Output medium. Print derives legibility from the viewing distance.
public enum SheetMedium: Equatable, Sendable {
    case screen
    /// Viewing distance in metres (wall calendar 1.5, desk planner 0.75).
    case print(viewingDistance: Double)
}

/// Which legibility band of the medium a preset uses.
public enum SheetRole: String, Sendable { case month, generous, tile }

/// Legibility limits of u and absolute label floors (cap heights, pt).
public struct SheetLegibility: Equatable, Sendable {
    public let uMin, uIdeal, uMax, weekdayFloor, weekNumberFloor: Double

    public init(uMin: Double,uIdeal: Double,uMax: Double,weekdayFloor: Double,weekNumberFloor: Double) {
        self.uMin = uMin; self.uIdeal = uIdeal; self.uMax = uMax
        self.weekdayFloor = weekdayFloor; self.weekNumberFloor = weekNumberFloor
    }

    /// Cap height in pt that fills `degrees` of visual angle at `metres`.
    public static func capHeight(viewingDistance metres: Double,degrees: Double) -> Double {
        metres*1000*tan(degrees * .pi/180)/25.4*72
    }

    /// Screen: platform floors. Print: 0.20° minimum, 0.33° ideal, max 1.6 × ideal.
    public static func of(_ medium: SheetMedium,role: SheetRole) throws -> Self {
        switch medium {
        case .screen:
            switch role {
            case .month: return Self(uMin:8,uIdeal:12.4,uMax:16,weekdayFloor:5.1,weekNumberFloor:4.7)
            case .generous: return Self(uMin:9.5,uIdeal:14.5,uMax:22,weekdayFloor:5.1,weekNumberFloor:4.7)
            case .tile: return Self(uMin:5.8,uIdeal:8,uMax:11,weekdayFloor:5.1,weekNumberFloor:4.7)
            }
        case let .print(d):
            guard d.isFinite, (0.2...10).contains(d) else { throw SheetLayoutError.invalidRequest }
            let ideal = capHeight(viewingDistance:d,degrees:0.33)
            return Self(uMin:capHeight(viewingDistance:d,degrees:0.20),uIdeal:ideal,uMax:1.6*ideal,
                        weekdayFloor:capHeight(viewingDistance:d,degrees:0.13),
                        weekNumberFloor:capHeight(viewingDistance:d,degrees:0.12))
        }
    }
}

/// Reference rows of a month grid (§8.4).
public enum SheetRowMode: String, Sendable {
    /// Natural 4–6 rows; maximum cell height per month.
    case fill
    /// Six reference rows, natural rows drawn; the rest stays below the grid,
    /// so grid top and row baselines match across a series.
    case natural6
    /// Six slots drawn; empty slots carry no date. Required for year tiles.
    case fixed6
}

public enum SheetNumberPlacement: String, Sendable {
    /// Compact: centred in a field cell.
    case center
    /// Folio: top left on the padding, entry space below.
    case topLeft
}

/// What the solver may give up when u_ideal does not fit (§5).
/// Default (decision 2026-12-21): `.compensate(maxStage: 4)`. Stages 1–4 are
/// applied only as far as needed, and every applied stage is in the report.
/// `.refuse` admits only the free stage 0 (cell ratio) and refuses anything
/// more, with a report. Stage 5 (preset change) is never taken silently: the
/// solver refuses with a report that names the suggested fallback preset.
public enum SheetFitting: Equatable, Sendable {
    case refuse
    case compensate(maxStage: Int)

    public static let standard = SheetFitting.compensate(maxStage:4)

    var maxStage: Int {
        switch self { case .refuse: 0; case let .compensate(n): Swift.min(Swift.max(n,0),4) }
    }
}

/// Geometry preset of a month sheet or year tile (§3.2, §6.2).
public struct SheetPreset: Equatable, Sendable {
    public var id: String
    public var role: SheetRole
    public var numberPlacement: SheetNumberPlacement
    public var cellWidth, cellHeight: SheetToken
    /// Admitted cell ratio w/h.
    public var cellRatio: ClosedRange<Double>
    public var padding: SheetToken
    public var gapX, gapY: SheetToken
    public var weekdayCap, weekNumberCap: Double
    public var titleCap: SheetToken
    public var titleShowsYear: Bool
    public var showsWeekdays: Bool
    /// Preferred form first; later forms are admitted in stage 3a only.
    public var weekdayForms: [WeekdaySymbolForm]
    public var showsWeekNumbers: Bool
    public var weekdayPadding, weekdayGap, weekNumberGap: Double
    public var titleGap: SheetToken
    public var margin: SheetToken
    /// Absolute margin floor in pt (print: grip and trim).
    public var marginFloor: Double
    public var rows: SheetRowMode
    /// Next preset of the fallback chain, suggested on a bottleneck.
    public var fallback: String?
    /// Image and decoration zones (§9). Empty by default.
    public var decoration = SheetDecoration()
    /// Extra cell height in u below the day number for a row of marks (0 = none).
    public var markReserve = 0.0
    /// Vertical position of the block when height remains (§3.5): top (default),
    /// optical (40 : 60 above : below) or centre.
    public var verticalAlignment = SheetVerticalAlignment.top
    /// Entries listed below the grid, such as holiday names ("6 Christi
    /// Himmelfahrt"). The solver measures them and reserves the lines they
    /// wrap to at the narrowest block width it can place.
    public var legendEntries: [String] = []

    /// The same preset with room for marks in every cell and the legend entries
    /// (`SheetMarks.legendEntries(in:)`) below the grid.
    public func reserving(marks: Bool,legend: [String] = []) -> SheetPreset {
        var copy = self
        copy.markReserve = marks ? 0.75 : 0
        copy.legendEntries = legend
        return copy
    }

    /// Folio entries (§12, our rule set): lines below the day number of a
    /// top-left preset, measured by the solver. `folioLines` is the most lines
    /// any day carries (0 = none), `folioTexts` every line, for the widest.
    public var folioLines = 0
    public var folioTexts: [String] = []

    /// The same preset with room for these folio entries (1–2 lines a day).
    public func reserving(entries: [CivilDate: [String]]) -> SheetPreset {
        var copy = self
        copy.folioLines = entries.values.map(\.count).max() ?? 0
        copy.folioTexts = entries.values.flatMap { $0 }
        return copy
    }

    /// The same preset with the given decoration zones.
    public func decorated(_ decoration: SheetDecoration) -> SheetPreset {
        var copy = self; copy.decoration = decoration; return copy
    }

    public static let compact = SheetPreset(
        id:"month-compact",role:.month,numberPlacement:.center,
        cellWidth:SheetToken(3.1,2.3,4.6),cellHeight:SheetToken(2.9,2.2,4.2),cellRatio:0.7...1.6,
        padding:SheetToken(0.55,0.30),gapX:SheetToken(0.28,0.12,0.8),gapY:SheetToken(0.28,0.12,0.8),
        weekdayCap:0.62,weekNumberCap:0.56,titleCap:SheetToken(2.0,1.5),titleShowsYear:true,
        showsWeekdays:true,weekdayForms:[.short,.narrow],showsWeekNumbers:true,
        weekdayPadding:0.45,weekdayGap:0.35,weekNumberGap:0.7,titleGap:SheetToken(1.5,0.9),
        margin:SheetToken(1.6,1.0),marginFloor:0,rows:.fill,fallback:"month-list")
    public static let generous = SheetPreset(
        id:"month-generous",role:.generous,numberPlacement:.topLeft,
        cellWidth:SheetToken(6.5,4.0,12),cellHeight:SheetToken(4.6,3.0,9),cellRatio:0.6...2.2,
        padding:SheetToken(0.6,0.35),gapX:SheetToken(0.5,0.2,1.4),gapY:SheetToken(0.5,0.2,1.4),
        weekdayCap:0.62,weekNumberCap:0.56,titleCap:SheetToken(3.2,2.2),titleShowsYear:true,
        showsWeekdays:true,weekdayForms:[.wide,.short,.narrow],showsWeekNumbers:true,
        weekdayPadding:0.45,weekdayGap:0.35,weekNumberGap:0.9,titleGap:SheetToken(2.0,1.2),
        margin:SheetToken(2.4,1.4),marginFloor:0,rows:.fill,fallback:"month-compact")
    /// Wall print; pair with `.print(viewingDistance: 1.5)`. Margin ≥ 10 mm.
    public static let wallPrint = SheetPreset(
        id:"month-wall-print",role:.month,numberPlacement:.topLeft,
        cellWidth:SheetToken(4.4,3.2,9),cellHeight:SheetToken(3.4,2.6,7),cellRatio:0.75...2.2,
        padding:SheetToken(0.45,0.30),gapX:SheetToken(0.35,0.15,1.0),gapY:SheetToken(0.35,0.15,1.0),
        weekdayCap:0.62,weekNumberCap:0.56,titleCap:SheetToken(2.4,1.8),titleShowsYear:true,
        showsWeekdays:true,weekdayForms:[.wide,.short,.narrow],showsWeekNumbers:true,
        weekdayPadding:0.45,weekdayGap:0.35,weekNumberGap:0.7,titleGap:SheetToken(1.4,0.9),
        margin:SheetToken(1.6,1.0),marginFloor:28.35,rows:.natural6,fallback:"month-compact")
    /// Month tile inside a year view: no margin, fixed six slots, initials.
    public static let yearTile = SheetPreset(
        id:"year-tile",role:.tile,numberPlacement:.center,
        cellWidth:SheetToken(2.4,1.9,3.2),cellHeight:SheetToken(2.0,1.6,2.8),cellRatio:1.0...1.5,
        padding:SheetToken(0.30,0.20),gapX:SheetToken(0.1,0,0.5),gapY:SheetToken(0.1,0,0.5),
        weekdayCap:0.62,weekNumberCap:0.56,titleCap:SheetToken(1.35,1.1),titleShowsYear:false,
        showsWeekdays:true,weekdayForms:[.narrow],showsWeekNumbers:false,
        weekdayPadding:0.35,weekdayGap:0.25,weekNumberGap:0.7,titleGap:SheetToken(1.1,0.7),
        margin:SheetToken(0,0),marginFloor:0,rows:.fixed6,fallback:nil)

    public static let all: [SheetPreset] = [.compact,.generous,.wallPrint,.yearTile]
    public static func named(_ id: String) -> SheetPreset? { all.first { $0.id == id } }
}


/// Stage-3 sub-steps: reserved areas that give way before the font does.
/// Marks and holidays on a sheet (step 3 of the TG10 plan; E1 §12 left them open).
/// Holidays draw their day number in the emphasis colour with the holiday name
/// as accessible name, and list the names below the grid where the preset
/// reserves legend lines. Marks need `markReserve` in the preset.
public struct SheetMarks: Sendable {
    /// Observed day → holiday names (one day can carry two).
    public var holidays: [CivilDate: [String]]
    /// Day → up to three marks, drawn as distinct shapes below the number.
    public var marks: [CivilDate: [AnnotationMark]]
    public init(holidays: [CivilDate: [String]] = [:],marks: [CivilDate: [AnnotationMark]] = [:]) {
        self.holidays = holidays; self.marks = marks
    }
    public var isEmpty: Bool { holidays.isEmpty && marks.isEmpty }
    /// "(substitute day)" in the sheet language, appended to the name of a
    /// holiday observed on a substitute day (such as Christmas on a Monday).
    public static func substituteNote(language: String) -> String {
        ["de": "(Ersatztag)", "en": "(substitute day)", "fr": "(jour de remplacement)", "pl": "(dzień zastępczy)"][language]
            ?? "(substitute day)"
    }
    /// The holiday entries of `month` in day order: "6 Christi Himmelfahrt".
    public func legendEntries(in month: SheetMonth) -> [(day: CivilDate,text: String)] {
        month.projection.cells.flatMap { cell -> [(day: CivilDate,text: String)] in
            guard case let .day(date) = cell, case let .day(_,_,number) = date.granule,
                  let names = holidays[date] else { return [] }
            return names.map { (date,"\(number) \($0)") }
        }
    }
}

public enum SheetReservedArea: String, Sendable, CaseIterable {
    /// 3a: shorter weekday forms.
    case weekdays
    /// 3b: smaller title, then the abbreviated month name.
    case title
    /// 3c: flatter band ratio, narrower side image. Only with decoration.
    case decoration
    /// 3d (day and week sheets, TG11): the large day number of a card, 5 u → 3.2 u.
    case dayNumber
}

/// Which condition binds u.
/// Where the content block sits when the sheet is taller than it needs (§3.5).
public enum SheetVerticalAlignment: String, Sendable {
    /// Anchored at the top; the rest below is a named free zone (notes, image).
    case top
    /// 40 % of the rest above, 60 % below: the optical centre.
    case optical
    case center

    var share: Double { switch self { case .top: 0; case .optical: 0.4; case .center: 0.5 } }
}

public enum SheetBinding: String, Sendable, Hashable { case width, height, title }

public enum SheetStatus: String, Sendable {
    /// u_ideal or more reached (stages 0–3).
    case ok
    /// u* exceeds u_max; u is capped and the remaining area distributed.
    case surplus
    /// Stage 4: all roles proportionally below u_ideal, at least u_min.
    case reduced
    /// Not even u_min fits at every admitted stage; see deficit and suggestion.
    case bottleneck
}

/// Every solve reports what happened (§3.6).
public struct SheetLayoutReport: Equatable, Sendable {
    public struct Step: Equatable, Sendable {
        public let stage: String
        public let uStar: Double
    }
    public let status: SheetStatus
    /// Highest applied compensation stage, 0…5.
    public let stage: Int
    public let reserved: [SheetReservedArea]
    public let u: Double
    public let uStar: Double
    public let trace: [Step]
    public let binding: SheetBinding?
    public let deficit: [SheetBinding: Double]
    public let suggestion: String?
    public let weekdayForm: WeekdaySymbolForm?
    public let titleAbbreviated: Bool
    /// The title stands in the calm area of the band artwork (opt-in).
    public var titleInArtwork = false
}

public enum SheetLayoutError: Error, Equatable, Sendable {
    case invalidRequest
    /// The request needs more than the fitting policy admits. The report says
    /// which stage would be needed, the binding axis and the deficit.
    case doesNotFit(SheetLayoutReport)
}


// MARK: - Decoration zones (§9)

/// How busy a placeholder or motif may be: dense at the edges, or airy with a quiet middle.
public enum SheetImageDensity: String, Sendable { case dense, airy }

public enum SheetEdge: String, Sendable { case left, right }

public enum SheetCorner: String, Sendable, CaseIterable, Comparable {
    case topLeft = "tl", topRight = "tr", bottomLeft = "bl", bottomRight = "br"
    public static func < (a: Self,b: Self) -> Bool {
        allCases.firstIndex(of:a)! < allCases.firstIndex(of:b)!
    }
    var isTop: Bool { self == .topLeft || self == .topRight }
    var isLeft: Bool { self == .topLeft || self == .bottomLeft }
}

/// Image zones and frame of a month sheet. Lengths are factors of u unless
/// marked pt. Zones are slots for month artwork: the renderer draws a
/// placeholder until an image is supplied (draft E1, §9).
public struct SheetDecoration: Equatable, Sendable {
    /// Full-width image band, width : height = ratio.
    public struct Band: Equatable, Sendable {
        public enum Anchor: String, Sendable {
            /// Above the title, across the content width.
            case top
            /// Between title and grid, across the block width.
            case between
        }
        public var ratio: Double
        public var anchor: Anchor
        /// Flatter ratios admitted in stage 3c, in order.
        public var ratios: [Double]
        /// Largest share of the inner height; print sheets cap it at 0.42.
        /// Opt-in: the month title stands in the artwork's calm area (from
        /// `SheetArtwork.titleArea`) when it fits there at least at the title's
        /// minimum size; otherwise it keeps its row. Top bands only.
        public var titleArea: SheetTitleArea?
        public var maxShare: Double
        public var density: SheetImageDensity
        public init(ratio: Double = 3,anchor: Anchor = .top,ratios: [Double] = [3,4,5,7],
                    maxShare: Double = 0.5,density: SheetImageDensity = .dense) {
            self.ratio = ratio; self.anchor = anchor; self.ratios = ratios
            self.maxShare = maxShare; self.density = density
        }
    }
    /// Side image beside the block, width : height = ratio (1, 3/4, 2/3).
    public struct Side: Equatable, Sendable {
        public var ratio: Double
        public var edge: SheetEdge
        /// Share of the content width; stage 3c drops to `minShare`.
        public var maxShare, minShare: Double
        public var gap: Double
        public var density: SheetImageDensity
        public init(ratio: Double = 1,edge: SheetEdge = .left,maxShare: Double = 0.40,minShare: Double = 0.22,
                    gap: Double = 1.6,density: SheetImageDensity = .dense) {
            self.ratio = ratio; self.edge = edge; self.maxShare = maxShare; self.minShare = minShare
            self.gap = gap; self.density = density
        }
    }
    /// Narrow colour strip along the block (0.6–0.7 u).
    public struct Marker: Equatable, Sendable {
        public var width: Double
        public var edge: SheetEdge
        public var gap: Double
        public init(width: Double = 0.7,edge: SheetEdge = .left,gap: Double = 0.9) {
            self.width = width; self.edge = edge; self.gap = gap
        }
    }
    public struct Frame: Equatable, Sendable {
        public enum Style: String, Sendable {
            /// Rule of 0.10 u, at least 0.75 pt.
            case line
            /// Painted border of 0.9 u.
            case band
        }
        public var style: Style
        public var lineWidth: Double
        public var lineFloor: Double
        public var bandWidth: Double
        /// Inner clearance c between frame and content.
        public var clearance: Double
        public var corners: Set<SheetCorner>
        /// Edge length q of a corner zone.
        public var cornerSize: Double
        /// The ornament sits centred on the corner and grows inwards by q/2.
        public var growsIn: Bool
        /// Distance between title and a corner zone.
        public var titleClearance: Double
        public init(style: Style = .line,lineWidth: Double = 0.10,lineFloor: Double = 0.75,bandWidth: Double = 0.9,
                    clearance: Double = 1.5,corners: Set<SheetCorner> = [],cornerSize: Double = 4.2,
                    growsIn: Bool = true,titleClearance: Double = 0.6) {
            self.style = style; self.lineWidth = lineWidth; self.lineFloor = lineFloor; self.bandWidth = bandWidth
            self.clearance = clearance; self.corners = corners; self.cornerSize = cornerSize
            self.growsIn = growsIn; self.titleClearance = titleClearance
        }
        /// Both top corners: the title is centred between them.
        public var centresTitle: Bool { corners.contains(.topLeft) && corners.contains(.topRight) }
    }
    public var band: Band?
    public var side: Side?
    public var marker: Marker?
    public var frame: Frame?
    /// Gap between an image zone and the block.
    public var imageGap: SheetToken

    public init(band: Band? = nil,side: Side? = nil,marker: Marker? = nil,frame: Frame? = nil,
                imageGap: SheetToken = SheetToken(1.6,1.0)) {
        self.band = band; self.side = side; self.marker = marker; self.frame = frame; self.imageGap = imageGap
    }

    public var isEmpty: Bool { band == nil && side == nil && marker == nil && frame == nil }
    /// Zones that stage 3c can give way: band ratio and side share.
    var isCompressible: Bool { band != nil || side != nil }
}
