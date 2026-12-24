import TemporalCore
import TemporalDesign

public struct MonthRenderer: Sendable {
    public let tokens: DesignTokens
    public let measurer: any TextMeasurer
    public init(tokens: DesignTokens,measurer: any TextMeasurer) {
        self.tokens = tokens; self.measurer = measurer
    }

    public func scene(projection: MonthProjection,profile: MonthProfile,mode: MonthContentMode,
                      theme name: ThemeName,size: Size) throws -> TemporalScene {
        let theme = try tokens.theme(name)
        let f = try tokens.foundation(for:name)
        let grid = try PeriodGrid(size:size,rows:projection.rows,tokens:f,profile:profile)
        let builder = MonthComponents(f:f,theme:theme,measurer:measurer)
        let days = Set(projection.cells.compactMap { cell -> CivilDate? in
            if case let .day(date) = cell { return date }; return nil
        })
        var selected: Set<CivilDate> = [], ranged: Set<CivilDate> = []
        var annotations: [CivilDate:[AnnotationMark]] = [:], bodies: [CivilDate:String] = [:]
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
        case let .annotation(values):
            guard Set(values.keys).isSubset(of:days) else { throw GraphicsError.invalidAnchor }
            guard values.values.allSatisfy({$0.count <= f.layout.annotationCapacity}) else { throw GraphicsError.annotationOverflow }
            annotations = values
        case let .content(values):
            guard profile == .folio else { throw GraphicsError.unsupportedMode }
            guard Set(values.keys).isSubset(of:days) else { throw GraphicsError.invalidAnchor }
            bodies = values
        }
        var elements = [builder.surface(Rect(x:0,y:0,width:size.width,height:size.height),role:.surface,fill:theme.paper)]
        elements.append(try builder.label(projection.title,in:grid.header,role:.periodTitle,size:f.type.title,color:theme.ink,display:true))
        for (i,label) in projection.weekdayLabels.enumerated() {
            let cell = grid.cells[i]
            let box = Rect(x:cell.x,y:grid.weekdayBand.y,width:cell.width,height:grid.weekdayBand.height)
            elements.append(try builder.label(label,in:box,role:.weekdayLabel,size:f.type.weekday,color:theme.muted,centered:true))
        }
        let ruleY = grid.weekdayBand.y+grid.weekdayBand.height-f.stroke.hairline
        elements.append(builder.surface(Rect(x:grid.header.x,y:ruleY,width:grid.header.width,height:f.stroke.hairline),
                                        role:.cellDivider,fill:theme.rule))
        // Each contiguous range segment is drawn once, with a split at every
        // week boundary. Cell identity remains visible in the day labels.
        for row in 0..<grid.rows {
            var col = 0
            while col < 7 {
                let index = row*7+col
                guard case let .day(day) = projection.cells[index], ranged.contains(day)
                else { col += 1; continue }
                let start = col
                col += 1
                while col < 7 {
                    guard case let .day(next) = projection.cells[row*7+col], ranged.contains(next) else { break }
                    col += 1
                }
                let cell = grid.cells[index]
                let inset = f.space.xs/2
                let box = Rect(x:cell.x+inset,y:cell.y+inset,width:cell.width*Double(col-start)-2*inset,height:cell.height-2*inset)
                elements.append(builder.surface(box,role:.highlightRange,fill:theme.accentSoft,stroke:theme.accent,radius:f.radius.small))
            }
        }
        for (i,cell) in projection.cells.enumerated() {
            let box = grid.cells[i]
            guard case let .day(date) = cell, case let .day(_,_,number) = date.granule else {
                elements.append(builder.surface(box,role:.emptyPadding)); continue
            }
            if selected.contains(date) {
                let inset = f.space.xs
                let inner = Rect(x:box.x+inset,y:box.y+inset,width:box.width-2*inset,height:box.height-2*inset)
                elements.append(builder.surface(inner,role:.highlightSingle,anchor:date,fill:theme.accentSoft,stroke:theme.accent,radius:f.radius.small))
            }
            if profile == .folio {
                let gap = f.space.xs/4
                let face = Rect(x:box.x+gap,y:box.y+gap,width:box.width-2*gap,height:box.height-2*gap)
                elements.append(builder.surface(face,role:.cellDivider,anchor:date,stroke:theme.rule,radius:f.radius.small))
            }
            let inset = f.layout.contentInset
            let numberSize = profile == .folio ? f.type.subtitle : f.type.day
            let numberTop = profile == .folio ? inset : f.space.sm
            let numberBox = Rect(x:box.x+inset,y:box.y+numberTop,width:box.width-2*inset,height:numberSize*1.5)
            let numberColor = projection.mutedDates.contains(date) ? theme.muted : theme.ink
            elements.append(try builder.label(String(number),in:numberBox,role:.dayNumber,anchor:date,
                                              size:numberSize,color:numberColor,centered:profile == .grid))
            let marks = annotations[date] ?? []
            for (j,mark) in marks.enumerated() {
                elements.append(try builder.annotation(mark,at:box,ordinal:j,count:marks.count,anchor:date))
            }
            if let body = bodies[date], !body.isEmpty {
                // Supplied line breaks only; no automatic wrapping or shrinking.
                let lines = body.split(separator:"\n",omittingEmptySubsequences:false)
                guard lines.count <= 2, lines.allSatisfy({ !$0.isEmpty }) else { throw GraphicsError.invalidText }
                let top = numberBox.y+numberBox.height+f.space.xs
                let lineHeight = f.type.caption*1.5
                let available = box.y+box.height-inset-top
                guard available >= f.layout.minimumContentBody, Double(lines.count)*lineHeight <= available
                else { throw GraphicsError.invalidViewport }
                for (lineIndex,line) in lines.enumerated() {
                    let bodyBox = Rect(x:box.x+inset,y:top+Double(lineIndex)*lineHeight,width:box.width-2*inset,height:lineHeight)
                    elements.append(try builder.label(String(line),in:bodyBox,role:.contentBody,anchor:date,size:f.type.caption,color:theme.accentInk))
                }
            }
        }
        return TemporalScene(size:size,title:projection.title,elements:elements)
    }
}
