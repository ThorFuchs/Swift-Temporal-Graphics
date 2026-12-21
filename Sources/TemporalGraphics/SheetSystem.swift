import Foundation
import TemporalFoundation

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
public enum SheetReservedArea: String, Sendable, CaseIterable {
    case weekdays, title
}

/// Which condition binds u.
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
}

public enum SheetLayoutError: Error, Equatable, Sendable {
    case invalidRequest
    /// The request needs more than the fitting policy admits. The report says
    /// which stage would be needed, the binding axis and the deficit.
    case doesNotFit(SheetLayoutReport)
}
