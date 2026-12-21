import TemporalCore
import TemporalFoundation
import TemporalDesign

/// TG10b year view: the year title and twelve month tiles drawn by the
/// month-sheet renderer at one shared u. Tile titles become facet titles;
/// each tile keeps its own decoration slot (band or side image) with month
/// artwork or a placeholder in the month's tone.
public struct YearSheetRenderer: Sendable {
    public let tokens: DesignTokens
    public let measurer: any SheetTextMeasurer
    public init(tokens: DesignTokens,measurer: any SheetTextMeasurer) {
        self.tokens = tokens; self.measurer = measurer
    }

    public func layout(months: [SheetMonth],preset: YearSheetPreset,medium: SheetMedium,size: Size,
                       mode: YearSheetMode = .sheet,fitting: SheetFitting = .standard,
                       faces: SheetTypefaces? = nil) throws -> YearSheetLayout {
        try YearSheetLayout(months:months,preset:preset,medium:medium,size:size,mode:mode,fitting:fitting,
                            faces:faces,measurer:measurer)
    }

    /// Twelve months of `year` in display order, for a year view.
    public static func months(year: Int,bridge: CalendarBridge) throws -> [SheetMonth] {
        try (1...12).map {
            try SheetMonth(month:CivilDate(calendarSystem:.gregorianISO,granule:.month(year:year,month:$0)),bridge:bridge)
        }
    }

    /// - Parameter artwork: month number (1–12) → artwork for that tile's image zone.
    public func scene(_ layout: YearSheetLayout,theme name: ThemeName,emphasizedWeekdays: Set<Weekday> = [.sunday],
                      artwork: [Int: SheetArtwork] = [:],marks: SheetMarks = SheetMarks()) throws -> TemporalScene {
        let theme = try tokens.theme(name)
        let g = layout.geometry
        let months = MonthSheetRenderer(tokens:tokens,measurer:measurer)
        var elements = [SceneElement(role:.surface,primitive:.rect(Rect(x:0,y:0,width:g.size.width,height:g.size.height),
                                                                    fill:theme.paper,stroke:nil,strokeWidth:0,radius:0))]
        if let title = g.title {
            elements.append(SceneElement(role:.periodTitle,primitive:.text(title.text,x:title.x,baseline:title.baseline,
                            style:TextStyle(fontFamily:g.tiles[0].layout.geometry.faces.title,size:title.fontSize,color:theme.ink)),
                            accessibilityLabel:title.text))
        }
        for tile in g.tiles {
            let deco = tile.layout.preset.decoration
            var slots: [MonthSheetGeometry.ImageZone.Kind: SheetArtwork] = [:]
            if let art = artwork[tile.layout.month.monthNumber] {
                if deco.band != nil { slots[.band] = art } else if deco.side != nil { slots[.side] = art }
            }
            // Each tile takes the marks of its own days.
            let days = Set(tile.layout.month.projection.cells.compactMap { cell -> CivilDate? in
                if case let .day(d) = cell { return d }; return nil
            })
            let own = SheetMarks(holidays:marks.holidays.filter { days.contains($0.key) },
                                 marks:marks.marks.filter { days.contains($0.key) })
            let scene = try months.scene(tile.layout,theme:name,emphasizedWeekdays:emphasizedWeekdays,artwork:slots,marks:own)
            for element in scene.elements where element.role != .surface {
                elements.append(SceneElement(role:element.role == .periodTitle ? .facetTitle : element.role,
                                             anchor:element.anchor,
                                             primitive:element.primitive.offset(x:tile.rect.x,y:tile.rect.y),
                                             accessibilityLabel:element.accessibilityLabel))
            }
        }
        let year = g.title?.text ?? layout.geometry.tiles[0].layout.month.year
        return TemporalScene(size:g.size,title:year,elements:elements)
    }
}

extension Primitive {
    /// The same primitive moved by (x, y).
    func offset(x dx: Double,y dy: Double) -> Primitive {
        func move(_ r: Rect) -> Rect { Rect(x:r.x+dx,y:r.y+dy,width:r.width,height:r.height) }
        switch self {
        case let .rect(r,fill,stroke,width,radius): return .rect(move(r),fill:fill,stroke:stroke,strokeWidth:width,radius:radius)
        case let .text(s,x,baseline,style): return .text(s,x:x+dx,baseline:baseline+dy,style:style)
        case let .circle(x,y,radius,fill): return .circle(x:x+dx,y:y+dy,radius:radius,fill:fill)
        case let .polygon(points,fill): return .polygon(points.map { Point(x:$0.x+dx,y:$0.y+dy) },fill:fill)
        case let .image(r,image): return .image(move(r),image)
        }
    }
}
