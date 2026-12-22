// SPDX-License-Identifier: Apache-2.0
import TemporalCore
import TemporalFoundation
import TemporalGraphics

/// The `sheet` object of a `calendar.sheet-month` or `calendar.sheet-year` document: the TG10
/// design system (draft E1) with one base unit u, the compensation policy and the image zones.
///
/// ```json
/// "sheet": {
///   "preset": "year-print",
///   "medium": { "print": 0.75 },
///   "fitting": "standard",
///   "layout": "sheet",
///   "columns": [3, 4],
///   "emphasizedWeekdays": ["sunday"],
///   "decoration": { "band": { "ratio": "4:1" } }
/// }
/// ```
///
/// Every key is optional. Image zones draw placeholders in the month's tone; month artwork is
/// supplied by a host through the renderer, never by the document.
public struct TemporalSheetOptions: Sendable {
    /// Month presets by id: `month-compact`, `month-generous`, `wall-print`.
    public let monthPreset: SheetPreset
    /// Year presets by id: `year-screen`, `year-print`.
    public let yearPreset: YearSheetPreset
    public let medium: SheetMedium
    public let fitting: SheetFitting
    /// Year views: a fixed sheet or a scrolling page whose height follows from the tiles.
    public let layout: YearSheetMode
    public let emphasizedWeekdays: Set<Weekday>
    /// Holiday preset of the Observance R2 edition (2024–2028), such as `de-national`, or nil.
    public let holidays: String?
    /// Month sheets: list the holiday names below the grid.
    public let holidayNames: Bool
    /// Month: draw the month list (preset `month-list`) instead of a sheet.
    public let list: Bool
    /// Month: follow the fallback chain (generous → compact → list) instead of refusing.
    public let followsFallback: Bool
    /// Month, day and week: flexible extents (§3.4) instead of the document size.
    public let extent: (width: SheetExtent, height: SheetExtent)?
    /// Day and week sheets (TG11): `day-card` or `day-folio`, `week-grid` or `week-strip`,
    /// with the arrangement, decoration and alignment of the document.
    public let dayWeekPreset: DayWeekSheetPreset

    /// Which sheet profile the options belong to.
    enum Kind { case month, year, day, week }

    static let keys: Set<String> = ["preset", "medium", "fitting", "layout", "columns", "emphasizedWeekdays", "decoration",
                                    "holidays", "holidayNames", "fallback", "verticalAlign", "extent", "arrangement"]
    /// Holiday presets of the bundled Observance R2 edition.
    public static let holidayPresets = ["de-national", "de-by-statewide", "gb-england-wales", "gb-scotland", "gb-northern-ireland",
                                        "fr-national", "us-federal-regular", "at-national", "ch-federal-only", "ch-zh-cantonwide",
                                        "it-national", "se-national", "no-national", "dk-national", "fi-national"]
    static let monthPresets: [String: SheetPreset] = ["month-compact": .compact, "month-generous": .generous,
                                                      "wall-print": .wallPrint]
    static let yearPresets: [String: YearSheetPreset] = ["year-screen": .screen, "year-print": .print]

    /// The defaults: compact month or screen year, screen medium, standard compensation.
    static let standard = Self(monthPreset: .compact, yearPreset: .screen, medium: .screen, fitting: .standard, layout: .sheet,
                               emphasizedWeekdays: [.sunday], holidays: nil, holidayNames: true,
                               list: false, followsFallback: false, extent: nil, dayWeekPreset: .dayCard)
    static func standard(_ kind: Kind) -> Self {
        let options = standard
        guard kind == .day || kind == .week else { return options }
        return Self(monthPreset: options.monthPreset, yearPreset: options.yearPreset, medium: .screen, fitting: .standard,
                    layout: .sheet, emphasizedWeekdays: [.sunday], holidays: nil, holidayNames: true, list: false,
                    followsFallback: false, extent: nil, dayWeekPreset: kind == .day ? .dayCard : .weekGrid)
    }

    init(monthPreset: SheetPreset, yearPreset: YearSheetPreset, medium: SheetMedium, fitting: SheetFitting,
         layout: YearSheetMode, emphasizedWeekdays: Set<Weekday>, holidays: String?, holidayNames: Bool,
         list: Bool, followsFallback: Bool, extent: (width: SheetExtent, height: SheetExtent)?,
         dayWeekPreset: DayWeekSheetPreset) {
        self.monthPreset = monthPreset; self.yearPreset = yearPreset; self.medium = medium
        self.fitting = fitting; self.layout = layout; self.emphasizedWeekdays = emphasizedWeekdays
        self.holidays = holidays; self.holidayNames = holidayNames
        self.list = list; self.followsFallback = followsFallback; self.extent = extent
        self.dayWeekPreset = dayWeekPreset
    }

    init(_ value: JSONValue, kind: Kind) throws(TemporalSpecError) {
        let at = "/sheet"
        let year = kind == .year, dayWeek = kind == .day || kind == .week
        let object = try value.object(at: at)
        try TemporalDiagramSpec.only(Self.keys, in: object, at: at)
        var month = SheetPreset.compact, yearPreset = YearSheetPreset.screen
        var dayWeekPreset: DayWeekSheetPreset = kind == .week ? .weekGrid : .dayCard
        var printPreset = false, list = false
        if let value = object["preset"] {
            let name = try value.string(at: at + "/preset")
            if dayWeek {
                let admitted = kind == .day ? ["day-card", "day-folio"] : ["week-grid", "week-strip"]
                guard admitted.contains(name), let preset = DayWeekSheetPreset.named(name) else {
                    throw TemporalSpecError("unknown preset \(name); expected " + admitted.joined(separator: " or "), at: at + "/preset")
                }
                dayWeekPreset = preset
            } else if year {
                guard let preset = Self.yearPresets[name] else {
                    throw TemporalSpecError("unknown year preset \(name); expected year-screen or year-print", at: at + "/preset")
                }
                yearPreset = preset; printPreset = name == "year-print"
            } else if name == "month-list" {
                list = true
            } else {
                guard let preset = Self.monthPresets[name] else {
                    throw TemporalSpecError("unknown month preset \(name); expected month-compact, month-generous, wall-print or month-list",
                                            at: at + "/preset")
                }
                month = preset; printPreset = name == "wall-print"
            }
        }
        // A print preset defaults to print at its usual distance: wall 1.5 m, year planner 0.75 m.
        var medium: SheetMedium = printPreset ? .print(viewingDistance: year ? 0.75 : 1.5) : .screen
        if let value = object["medium"] {
            if case .string(let name) = value {
                guard name == "screen" else { throw TemporalSpecError("medium must be screen or {\"print\": metres}", at: at + "/medium") }
                medium = .screen
            } else {
                let print = try value.object(at: at + "/medium")
                try TemporalDiagramSpec.only(["print"], in: print, at: at + "/medium")
                let metres = try print.required("print", at: at + "/medium").number(at: at + "/medium/print")
                guard (0.2...10).contains(metres) else {
                    throw TemporalSpecError("the viewing distance is 0.2 to 10 metres", at: at + "/medium/print")
                }
                medium = .print(viewingDistance: metres)
            }
        }
        var fitting = SheetFitting.standard
        if let value = object["fitting"] {
            if case .string(let name) = value {
                switch name {
                case "standard": fitting = .standard
                case "refuse": fitting = .refuse
                default: throw TemporalSpecError("fitting must be standard, refuse or {\"maxStage\": 0…4}", at: at + "/fitting")
                }
            } else {
                let policy = try value.object(at: at + "/fitting")
                try TemporalDiagramSpec.only(["maxStage"], in: policy, at: at + "/fitting")
                let stage = try policy.required("maxStage", at: at + "/fitting").integer(at: at + "/fitting/maxStage")
                guard (0...4).contains(stage) else { throw TemporalSpecError("maxStage is 0 to 4", at: at + "/fitting/maxStage") }
                fitting = .compensate(maxStage: stage)
            }
        }
        var layout = YearSheetMode.sheet
        if let value = object["layout"] {
            guard year else { throw TemporalSpecError("only calendar.sheet-year has a layout", at: at + "/layout") }
            let name = try value.string(at: at + "/layout")
            guard let mode = YearSheetMode(rawValue: name) else {
                throw TemporalSpecError("layout must be sheet or scroll", at: at + "/layout")
            }
            layout = mode
        }
        if let value = object["columns"] {
            guard year else { throw TemporalSpecError("only calendar.sheet-year has columns", at: at + "/columns") }
            var columns: [Int] = []
            for (index, item) in try value.array(at: at + "/columns").enumerated() {
                let count = try item.integer(at: at + "/columns/\(index)")
                guard [1, 2, 3, 4, 6].contains(count), !columns.contains(count) else {
                    throw TemporalSpecError("columns are distinct values of 1, 2, 3, 4 and 6", at: at + "/columns/\(index)")
                }
                columns.append(count)
            }
            guard !columns.isEmpty else { throw TemporalSpecError("expected at least one column count", at: at + "/columns") }
            yearPreset.columns = columns
        }
        var emphasized: Set<Weekday> = [.sunday]
        if let value = object["emphasizedWeekdays"] {
            emphasized = []
            for (index, item) in try value.array(at: at + "/emphasizedWeekdays").enumerated() {
                emphasized.insert(try TemporalDiagramSpec.weekday(item, at: at + "/emphasizedWeekdays/\(index)"))
            }
        }
        if let value = object["decoration"] {
            let decoration = try Self.decoration(value, at: at + "/decoration", dayWeek: dayWeek)
            if dayWeek {
                guard decoration.marker == nil, decoration.frame == nil else {
                    throw TemporalSpecError("day and week sheets take a band or, on a day card, a side image", at: at + "/decoration")
                }
                guard decoration.side == nil || dayWeekPreset.view == .dayCard else {
                    throw TemporalSpecError("only the day card takes a side image", at: at + "/decoration/side")
                }
            }
            month = month.decorated(decoration)
            yearPreset = yearPreset.decorated(decoration)
            dayWeekPreset = dayWeekPreset.decorated(decoration)
        }
        if let value = object["arrangement"] {
            let p = at + "/arrangement"
            guard dayWeek else { throw TemporalSpecError("only day and week sheets have an arrangement", at: p) }
            let admitted: [DayWeekArrangement] = switch dayWeekPreset.view {
            case .dayCard: [.auto]
            case .dayFolio: [.auto, .beside, .stacked]
            case .weekStrip: [.auto, .horizontal, .vertical]
            case .weekGrid: [.auto, .sevenColumns, .fourThree]
            }
            guard let arrangement = DayWeekArrangement(rawValue: try value.string(at: p)), admitted.contains(arrangement) else {
                throw TemporalSpecError("arrangement of \(dayWeekPreset.id) must be " + admitted.map(\.rawValue).joined(separator: ", "), at: p)
            }
            dayWeekPreset.arrangement = arrangement
        }
        var holidays: String?
        if let value = object["holidays"] {
            let name = try value.string(at: at + "/holidays")
            guard Self.holidayPresets.contains(name) else {
                throw TemporalSpecError("unknown holiday preset \(name); expected one of "
                                        + Self.holidayPresets.joined(separator: ", "), at: at + "/holidays")
            }
            holidays = name
        }
        var names = true
        if let value = object["holidayNames"] {
            guard case .bool(let flag) = value else { throw TemporalSpecError("expected true or false", at: at + "/holidayNames") }
            guard !year, !dayWeek else { throw TemporalSpecError("only calendar.sheet-month lists holiday names", at: at + "/holidayNames") }
            names = flag
        }
        var follows = false
        if let value = object["fallback"] {
            guard !year, kind != .day else { throw TemporalSpecError("only calendar.sheet-month and calendar.sheet-week have a fallback", at: at + "/fallback") }
            switch try value.string(at: at + "/fallback") {
            case "none": follows = false
            case "chain": follows = true
            default: throw TemporalSpecError("fallback must be none or chain", at: at + "/fallback")
            }
        }
        if let value = object["verticalAlign"] {
            guard !year else { throw TemporalSpecError("year views have no vertical alignment", at: at + "/verticalAlign") }
            guard let alignment = SheetVerticalAlignment(rawValue: try value.string(at: at + "/verticalAlign")) else {
                throw TemporalSpecError("verticalAlign must be top, optical or center", at: at + "/verticalAlign")
            }
            month.verticalAlignment = alignment
            dayWeekPreset.verticalAlignment = alignment
        }
        var extent: (width: SheetExtent, height: SheetExtent)?
        if let value = object["extent"] {
            let p = at + "/extent"
            guard !year else { throw TemporalSpecError("year views take the document size", at: p) }
            guard !list else { throw TemporalSpecError("the month list takes the document size", at: p) }
            let axes = try value.object(at: p)
            try TemporalDiagramSpec.only(["width", "height"], in: axes, at: p)
            let width = try Self.extent(axes["width"], at: p + "/width")
            let height = try Self.extent(axes["height"], at: p + "/height")
            guard width != .content || height != .content else {
                throw TemporalSpecError("at most one axis follows the content", at: p)
            }
            extent = (width, height)
        }
        self.init(monthPreset: month, yearPreset: yearPreset, medium: medium, fitting: fitting, layout: layout,
                  emphasizedWeekdays: emphasized, holidays: holidays, holidayNames: names,
                  list: list, followsFallback: follows, extent: extent, dayWeekPreset: dayWeekPreset)
    }

    /// An axis: a number (fixed), `[minimum, ideal, maximum]` or `"content"`; missing = content.
    private static func extent(_ value: JSONValue?, at: String) throws(TemporalSpecError) -> SheetExtent {
        guard let value else { return .content }
        if case .string(let name) = value {
            guard name == "content" else { throw TemporalSpecError("expected a number, [min, ideal, max] or content", at: at) }
            return .content
        }
        let extent: SheetExtent
        if case .array(let items) = value {
            guard items.count == 3 else { throw TemporalSpecError("expected [minimum, ideal, maximum]", at: at) }
            var v: [Double] = []
            for (i, item) in items.enumerated() { v.append(try item.number(at: at + "/\(i)")) }
            extent = .range(minimum: v[0], ideal: v[1], maximum: v[2])
        } else {
            extent = .fixed(try value.number(at: at))
        }
        guard extent.isValid else {
            throw TemporalSpecError("an extent is 1 to 20000 pt with minimum ≤ ideal ≤ maximum", at: at)
        }
        return extent
    }

    private static func decoration(_ value: JSONValue, at: String, dayWeek: Bool = false) throws(TemporalSpecError) -> SheetDecoration {
        let object = try value.object(at: at)
        try TemporalDiagramSpec.only(["band", "side", "marker", "frame"], in: object, at: at)
        var result = SheetDecoration()
        if let value = object["band"] {
            let p = at + "/band", band = try value.object(at: p)
            try TemporalDiagramSpec.only(["ratio", "anchor", "density"], in: band, at: p)
            var zone = SheetDecoration.Band()
            if let ratio = band["ratio"] {
                zone.ratio = try Self.ratio(ratio, admitted: dayWeek ? [3, 4, 5, 6, 7] : [3, 4, 5, 7], at: p + "/ratio")
            }
            if let anchor = band["anchor"] {
                guard let value = SheetDecoration.Band.Anchor(rawValue: try anchor.string(at: p + "/anchor")) else {
                    throw TemporalSpecError("anchor must be top or between", at: p + "/anchor")
                }
                zone.anchor = value
            }
            if let density = band["density"] { zone.density = try Self.density(density, at: p + "/density") }
            result.band = zone
        }
        if let value = object["side"] {
            let p = at + "/side", side = try value.object(at: p)
            try TemporalDiagramSpec.only(["ratio", "edge", "density"], in: side, at: p)
            var zone = SheetDecoration.Side()
            if let ratio = side["ratio"] {
                zone.ratio = try Self.ratio(ratio, admitted: [1, 0.75, 2.0 / 3], at: p + "/ratio")
            }
            if let edge = side["edge"] { zone.edge = try Self.edge(edge, at: p + "/edge") }
            if let density = side["density"] { zone.density = try Self.density(density, at: p + "/density") }
            result.side = zone
        }
        if let value = object["marker"] {
            let p = at + "/marker", marker = try value.object(at: p)
            try TemporalDiagramSpec.only(["edge"], in: marker, at: p)
            var zone = SheetDecoration.Marker()
            if let edge = marker["edge"] { zone.edge = try Self.edge(edge, at: p + "/edge") }
            result.marker = zone
        }
        if let value = object["frame"] {
            let p = at + "/frame", frame = try value.object(at: p)
            try TemporalDiagramSpec.only(["style", "corners"], in: frame, at: p)
            var zone = SheetDecoration.Frame()
            if let style = frame["style"] {
                guard let value = SheetDecoration.Frame.Style(rawValue: try style.string(at: p + "/style")) else {
                    throw TemporalSpecError("style must be line or band", at: p + "/style")
                }
                zone.style = value
            }
            if let corners = frame["corners"] {
                for (index, item) in try corners.array(at: p + "/corners").enumerated() {
                    guard let corner = SheetCorner(rawValue: try item.string(at: p + "/corners/\(index)")) else {
                        throw TemporalSpecError("a corner is tl, tr, bl or br", at: p + "/corners/\(index)")
                    }
                    zone.corners.insert(corner)
                }
            }
            result.frame = zone
        }
        guard result.side == nil || result.marker == nil || result.side?.edge != result.marker?.edge else {
            throw TemporalSpecError("the side image and the marker strip take the same edge", at: at + "/marker")
        }
        return result
    }

    /// `4`, `"4:1"` or `"2:3"`; only the admitted ratios of the zone.
    private static func ratio(_ value: JSONValue, admitted: [Double], at: String) throws(TemporalSpecError) -> Double {
        let ratio: Double
        if case .string(let text) = value {
            let parts = text.split(separator: ":", omittingEmptySubsequences: false)
            guard parts.count == 2, let w = Double(parts[0]), let h = Double(parts[1]), w > 0, h > 0 else {
                throw TemporalSpecError("expected a ratio such as 3:1", at: at)
            }
            ratio = w / h
        } else {
            ratio = try value.number(at: at)
        }
        guard let match = admitted.first(where: { abs($0 - ratio) < 1e-9 }) else {
            let names = admitted.map { $0 >= 1 ? "\(Int($0)):1" : $0 == 0.75 ? "3:4" : "2:3" }
            throw TemporalSpecError("the ratio must be one of " + names.joined(separator: ", "), at: at)
        }
        return match
    }

    private static func edge(_ value: JSONValue, at: String) throws(TemporalSpecError) -> SheetEdge {
        guard let edge = SheetEdge(rawValue: try value.string(at: at)) else {
            throw TemporalSpecError("edge must be left or right", at: at)
        }
        return edge
    }

    private static func density(_ value: JSONValue, at: String) throws(TemporalSpecError) -> SheetImageDensity {
        guard let density = SheetImageDensity(rawValue: try value.string(at: at)) else {
            throw TemporalSpecError("density must be dense or airy", at: at)
        }
        return density
    }
}
