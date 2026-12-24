import TemporalCore
import TemporalDesign

public struct MonthFacetRenderer: Sendable {
    public let tokens: DesignTokens
    public let measurer: any TextMeasurer
    public init(tokens: DesignTokens,measurer: any TextMeasurer) {
        self.tokens = tokens; self.measurer = measurer
    }

    public func scene(projection p: MonthFacetProjection,mode: MonthFacetMode,
                      theme name: ThemeName,size: Size) throws -> TemporalScene {
        let f = try tokens.foundation(for:name), theme = try tokens.theme(name)
        let layout = try MonthFacetLayout(size:size,count:p.months.count,tokens:f)
        let builder = MonthComponents(f:f,theme:theme,measurer:measurer)
        let allDays = Set(p.days)
        var singles: Set<CivilDate> = [], ranged: Set<CivilDate> = []
        var annotations: [CivilDate:[AnnotationMark]] = [:]
        switch mode {
        case .structure: break
        case let .highlight(days,ranges):
            guard days.isSubset(of:allDays) else { throw GraphicsError.invalidAnchor }
            singles = days
            for range in ranges {
                guard range.first.granule.kind == .day,
                      range.first.calendarSystem == p.months[0].month.calendarSystem else { throw GraphicsError.invalidAnchor }
                for day in allDays where try range.contains(day) { ranged.insert(day) }
            }
        case let .annotation(values):
            guard Set(values.keys).isSubset(of:allDays) else { throw GraphicsError.invalidAnchor }
            guard values.values.allSatisfy({$0.count <= f.layout.annotationCapacity}) else { throw GraphicsError.annotationOverflow }
            annotations = values
        }
        var elements = [builder.surface(Rect(x:0,y:0,width:size.width,height:size.height),role:.surface,fill:theme.paper)]
        elements.append(try builder.label(p.title,in:layout.title,role:.periodTitle,size:f.type.title,color:theme.ink,display:true))
        for (i,month) in p.months.enumerated() {
            let rect = layout.facets[i]
            elements.append(try builder.label(p.monthLabels[i],
                in:Rect(x:rect.x,y:rect.y,width:rect.width,height:layout.titleHeight),
                role:.facetTitle,anchor:month.month,size:f.type.period,color:theme.ink,display:true))
            for (j,label) in month.weekdayLabels.enumerated() {
                let col = layout.cell(facet:i,index:j)
                let box = Rect(x:col.x,y:rect.y+layout.titleHeight,width:col.width,height:layout.weekdayHeight)
                elements.append(try builder.label(label,in:box,role:.weekdayLabel,size:f.type.weekday,color:theme.muted,centered:true))
            }
            elements.append(builder.surface(Rect(x:rect.x,y:rect.y+layout.gridOffset-f.stroke.hairline,
                width:rect.width,height:f.stroke.hairline),role:.cellDivider,fill:theme.rule))

            let cells = month.cells + Array(repeating:MonthCell.padding,count:42-month.cells.count)
            // Range runs are clipped to admitted days and split at week and facet boundaries.
            for row in 0..<6 {
                var col = 0
                while col < 7 {
                    let index = row*7+col
                    guard case let .day(day) = cells[index],ranged.contains(day) else { col += 1; continue }
                    let start = col
                    col += 1
                    while col < 7 {
                        guard case let .day(next) = cells[row*7+col],ranged.contains(next) else { break }
                        col += 1
                    }
                    let box = layout.cell(facet:i,index:index), inset = f.space.xs/4
                    elements.append(builder.surface(Rect(x:box.x+inset,y:box.y+inset,
                        width:box.width*Double(col-start)-2*inset,height:box.height-2*inset),
                        role:.highlightRange,fill:theme.accentSoft,stroke:theme.accent,radius:f.radius.small))
                }
            }
            for (j,cell) in cells.enumerated() {
                let box = layout.cell(facet:i,index:j)
                guard case let .day(day) = cell,case let .day(_,_,number) = day.granule else {
                    elements.append(builder.surface(box,role:.emptyPadding)); continue
                }
                if singles.contains(day) {
                    let inset = f.space.xs/2
                    elements.append(builder.surface(Rect(x:box.x+inset,y:box.y+inset,
                        width:box.width-2*inset,height:box.height-2*inset),
                        role:.highlightSingle,anchor:day,fill:theme.accentSoft,stroke:theme.accent,radius:f.radius.small))
                }
                let numberBox = Rect(x:box.x+f.space.xs/2,y:box.y+f.space.xs/2,
                    width:box.width-f.space.xs,height:f.type.smallDay*1.5)
                elements.append(try builder.label(String(number),in:numberBox,role:.dayNumber,anchor:day,
                    size:f.type.smallDay,color:month.mutedDates.contains(day) ? theme.muted : theme.ink,centered:true))
                let marks = annotations[day] ?? []
                for (ordinal,mark) in marks.enumerated() {
                    elements.append(try builder.annotation(mark,at:box,ordinal:ordinal,count:marks.count,anchor:day,compact:true))
                }
            }
        }
        return TemporalScene(size:size,title:p.title,elements:elements,fiscalIdentity:p.fiscalIdentity)
    }
}
