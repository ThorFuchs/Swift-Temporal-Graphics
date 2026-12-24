import TemporalCore
import TemporalFoundation
import TemporalDesign

/// TG10 month sheet: one solved geometry, drawn as admitted scene components.
/// Decoration zones (band, side image, marker, frame, corners) are drawn as
/// placeholders anchored to the month (TG10c), or with supplied month
/// artwork (`SheetArtwork`, cover crop around its focal point).
/// Modes: structure and highlight; marks and holidays through `SheetMarks`,
/// folio entries through `entries` on a top-left preset with a reserve.
public struct MonthSheetRenderer: Sendable {
    public let tokens: DesignTokens
    public let measurer: any SheetTextMeasurer
    public init(tokens: DesignTokens,measurer: any SheetTextMeasurer) {
        self.tokens = tokens; self.measurer = measurer
    }

    public func layout(month: SheetMonth,preset: SheetPreset,medium: SheetMedium,size: Size,
                       fitting: SheetFitting = .standard,faces: SheetTypefaces? = nil) throws -> MonthSheetLayout {
        try MonthSheetLayout(month:month,preset:preset,medium:medium,size:size,fitting:fitting,
                             faces:faces,measurer:measurer)
    }

    public func scene(_ layout: MonthSheetLayout,mode: MonthContentMode = .structure,theme name: ThemeName,
                      emphasizedWeekdays: Set<Weekday> = [.sunday],
                      artwork: [MonthSheetGeometry.ImageZone.Kind: SheetArtwork] = [:],
                      marks: SheetMarks = SheetMarks(),
                      entries: [CivilDate: [String]] = [:]) throws -> TemporalScene {
        let theme = try tokens.theme(name), f = try tokens.foundation(for:name)
        let g = layout.geometry, month = layout.month, p = layout.preset, faces = g.faces
        let projection = month.projection
        let days = Set(projection.cells.compactMap { cell -> CivilDate? in
            if case let .day(d) = cell { return d }; return nil
        })
        var selected: Set<CivilDate> = [], ranged: Set<CivilDate> = []
        switch mode {
        case .structure: break
        case let .highlight(singles,ranges):
            guard singles.isSubset(of:days) else { throw GraphicsError.invalidAnchor }
            selected = singles
            for range in ranges {
                guard range.first.granule.kind == .day, range.first.calendarSystem == projection.month.calendarSystem
                else { throw GraphicsError.invalidAnchor }
                for day in days where try range.contains(day) { ranged.insert(day) }
            }
        case .annotation, .content: throw GraphicsError.unsupportedMode
        }
        // Marks need the reserve below the number; every anchor lies in the month.
        guard Set(marks.marks.keys).isSubset(of:days) else { throw GraphicsError.invalidAnchor }
        guard marks.marks.values.allSatisfy({ (1...3).contains($0.count) }) else { throw GraphicsError.annotationOverflow }
        if !marks.marks.isEmpty, g.markReserve <= 0 { throw GraphicsError.unsupportedMode }
        guard marks.holidays.values.allSatisfy({ !$0.isEmpty && $0.allSatisfy { !$0.isEmpty && $0.count <= 80 } })
        else { throw GraphicsError.invalidText }
        // Folio entries need the reserve of a top-left preset (`reserving(entries:)`).
        if !entries.isEmpty {
            guard let folio = g.folio, p.numberPlacement == .topLeft else { throw GraphicsError.unsupportedMode }
            guard Set(entries.keys).isSubset(of:days) else { throw GraphicsError.invalidAnchor }
            guard entries.values.allSatisfy({ (1...folio.lines).contains($0.count) }) else { throw GraphicsError.annotationOverflow }
        }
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
        // Decoration zones (§9): placeholders until month artwork takes the slots.
        if !p.decoration.isEmpty {
            guard let paper = SheetColor(hex:theme.paper) else { throw GraphicsError.invalidText }
            elements += try SheetDecorationPainter(geometry:g,month:month,paper:paper,muted:theme.muted,
                                                   labelFace:faces.weekNumber,measurer:measurer,
                                                   artwork:artwork).background()
        }
        // Title: month name in ink, year lighter, left on the content block.
        let name = g.title.abbreviated ? month.monthAbbreviation : month.monthName
        if let o = g.title.overlay {
            // Title over the artwork: the catalogue's proofed ink, name over year.
            elements.append(text(name,x:o.nameX,baseline:o.nameBaseline,size:o.nameFontSize,family:faces.title,
                                 color:o.ink,role:.periodTitle,label:"\(month.monthName) \(month.year)"))
            if p.titleShowsYear { elements.append(text(month.year,x:o.yearX,baseline:o.yearBaseline,size:o.yearFontSize,family:faces.titleYear,
                                 color:o.ink,role:.periodTitle)) }
        } else {
            elements.append(text(name,x:g.title.x,baseline:g.title.baseline,size:g.title.fontSize,family:faces.title,
                                 color:theme.ink,role:.periodTitle,label:"\(month.monthName) \(month.year)"))
        }
        if p.titleShowsYear, g.title.overlay == nil {
            elements.append(text(month.year,x:g.title.x+g.title.yearOffset,baseline:g.title.baseline,size:g.title.yearFontSize,
                                 family:faces.titleYear,color:theme.muted,role:.periodTitle))
        }
        // Weekday column heads; every form keeps the full name as accessible name.
        if let wd = g.weekdays, let labels = month.weekdayLabels[wd.form] {
            let face = wd.form == .wide ? faces.weekdayWide : faces.weekday
            for (i,label) in labels.enumerated() {
                let cell = g.cell(row:0,column:i)
                let w = try width(label,size:wd.fontSize,family:face)
                let x = p.numberPlacement == .center ? cell.x+(cell.width-w)/2 : cell.x+g.padding
                elements.append(text(label,x:x,baseline:wd.baseline,size:wd.fontSize,family:face,
                                     color:theme.muted,role:.weekdayLabel,label:month.weekdayNames[i]))
            }
        }
        // Week column: right-aligned, same baseline as the day numbers of its row.
        // With a mark reserve the number and the mark row are centred as one stack.
        func dayBaseline(_ cell: Rect) -> Double {
            p.numberPlacement == .center ? cell.y+(cell.height-g.markReserve)/2+g.u/2 : cell.y+g.padding+g.u
        }
        if let wk = g.weekColumn {
            if let wd = g.weekdays {
                let w = try width(month.weekNumberHeading,size:wd.headingFontSize,family:faces.weekHeading)
                elements.append(text(month.weekNumberHeading,x:wk.x+wk.width-w,baseline:wd.baseline,size:wd.headingFontSize,
                                     family:faces.weekHeading,color:theme.muted,role:.weekIdentity))
            }
            for row in 0..<month.rows {
                let value = String(month.weekNumber(row:row))
                let w = try width(value,size:wk.fontSize,family:faces.weekNumber)
                elements.append(text(value,x:wk.x+wk.width-w,baseline:dayBaseline(g.cell(row:row,column:0)),
                                     size:wk.fontSize,family:faces.weekNumber,color:theme.muted,role:.weekIdentity,
                                     anchor:month.weekNumbers[row],label:month.weekAccessibleName(row:row)))
            }
        }
        for (index,cell) in projection.cells.enumerated() {
            let box = g.cell(row:index/7,column:index%7)
            guard case let .day(date) = cell, case let .day(_,_,number) = date.granule else { continue }
            switch p.numberPlacement {
            case .center:
                elements.append(SceneElement(role:.cellSurface,anchor:date,primitive:.rect(box,fill:theme.missing,stroke:nil,
                                                                                         strokeWidth:0,radius:f.radius.small)))
            case .topLeft:
                elements.append(SceneElement(role:.cellDivider,anchor:date,primitive:.rect(
                    Rect(x:box.x,y:box.y,width:box.width,height:f.stroke.hairline),fill:theme.rule,stroke:nil,strokeWidth:0,radius:0)))
            }
            if ranged.contains(date) {
                elements.append(SceneElement(role:.highlightRange,anchor:date,primitive:.rect(box,fill:theme.accentSoft,stroke:nil,
                                                                                            strokeWidth:0,radius:f.radius.small)))
            }
            if selected.contains(date) {
                let inset = f.stroke.normal
                elements.append(SceneElement(role:.highlightSingle,anchor:date,primitive:.rect(
                    Rect(x:box.x+inset,y:box.y+inset,width:box.width-2*inset,height:box.height-2*inset),
                    fill:nil,stroke:theme.accent,strokeWidth:f.stroke.normal,radius:f.radius.small)))
            }
            let value = String(number)
            let w = try width(value,size:g.dayFontSize,family:faces.day)
            guard w+2*g.padding <= box.width+1e-6 else { throw GraphicsError.textDoesNotFit }
            let x = p.numberPlacement == .center ? box.x+(box.width-w)/2 : box.x+g.padding
            let holiday = marks.holidays[date]
            let color = holiday != nil || emphasizedWeekdays.contains(month.weekdays[index%7]) ? theme.warmInk : theme.ink
            elements.append(text(value,x:x,baseline:dayBaseline(box),size:g.dayFontSize,family:faces.day,
                                 color:color,role:.dayNumber,anchor:date,
                                 label:holiday.map { "\(number). \(month.monthName): " + $0.joined(separator:", ") }))
            if let lines = entries[date], let folio = g.folio {
                for (n,line) in lines.enumerated() {
                    guard try width(line,size:folio.fontSize,family:faces.weekNumber)+2*g.padding <= box.width+1e-6
                    else { throw GraphicsError.textDoesNotFit }
                    elements.append(text(line,x:box.x+g.padding,baseline:box.y+folio.firstBaseline+Double(n)*folio.lineHeight,
                                         size:folio.fontSize,family:faces.weekNumber,color:theme.ink,role:.contentBody,anchor:date))
                }
            }
            if let row = marks.marks[date] {
                let r = 0.2*g.u, step = 2*r+0.25*g.u
                let cy = dayBaseline(box)+0.25*g.u+g.markReserve/2
                let x0 = p.numberPlacement == .center ? box.x+box.width/2-Double(row.count-1)*step/2 : box.x+g.padding+r
                guard Double(row.count)*2*r+Double(row.count-1)*0.25*g.u <= box.width else { throw GraphicsError.annotationOverflow }
                for (i,mark) in row.enumerated() {
                    elements.append(SheetMarkGlyph.element(mark,date:date,cx:x0+Double(i)*step,cy:cy,r:r,theme:theme))
                }
            }
        }
        // Holiday names below the grid: "6 Heilige Drei Könige", wrapped at the block width.
        if let legend = g.legend {
            let entries = marks.legendEntries(in:month).map { ($0.day,$0.text) }
            var lines: [[(CivilDate,String)]] = [[]]
            var widthUsed = 0.0
            // A space run alone has no outline to measure: the gap is 1.6 × the legend cap height.
            let gapWidth = 1.6*legend.capHeight
            for entry in entries {
                let w = try width(entry.1,size:legend.fontSize,family:faces.weekNumber)
                guard w <= legend.width else { throw GraphicsError.textDoesNotFit }
                if !lines[lines.count-1].isEmpty, widthUsed+gapWidth+w > legend.width {
                    lines.append([]); widthUsed = 0
                }
                widthUsed += (lines[lines.count-1].isEmpty ? 0 : gapWidth)+w
                lines[lines.count-1].append(entry)
            }
            guard lines.count <= legend.lines else { throw GraphicsError.textDoesNotFit }
            for (n,line) in lines.enumerated() {
                var x = legend.x
                let baseline = legend.top+legend.capHeight+Double(n)*legend.lineHeight
                for (date,value) in line {
                    elements.append(text(value,x:x,baseline:baseline,size:legend.fontSize,family:faces.weekNumber,
                                         color:theme.muted,role:.contentBody,anchor:date))
                    x += try width(value,size:legend.fontSize,family:faces.weekNumber)+gapWidth
                }
            }
        }
        return TemporalScene(size:g.size,title:"\(month.monthName) \(month.year)",elements:elements)
    }
}
