import TemporalCore
import TemporalDesign

public struct DayWeekRenderer: Sendable {
    public let tokens: DesignTokens
    public let measurer: any TextMeasurer
    public init(tokens: DesignTokens,measurer: any TextMeasurer) {
        self.tokens=tokens; self.measurer=measurer
    }
    public func scene(projection p: DayWeekProjection,profile: DayWeekProfile,mode: DayWeekMode,
                      theme name: ThemeName,size: Size,orientation: WeekStripOrientation = .horizontal) throws -> TemporalScene {
        let f=try tokens.foundation(for:name), theme=try tokens.theme(name)
        let isDay=profile == .dayCard || profile == .dayFolio
        guard p.days.count == (isDay ? 1 : 7) else { throw GraphicsError.invalidAnchor }
        let layout=try DayWeekLayout(profile:profile,orientation:orientation,size:size,tokens:f,
                                     hasWeekIdentity:p.isoWeek != nil)
        let b=MonthComponents(f:f,theme:theme,measurer:measurer)
        let visible=Set(p.days.map(\.date))
        var single: Set<CivilDate>=[], ranged: Set<CivilDate>=[]
        var marks: [CivilDate:[AnnotationMark]]=[:], contents: [CivilDate:[String]]=[:]
        switch mode {
        case .structure: break
        case let .highlight(days,ranges):
            guard days.isSubset(of:visible) else { throw GraphicsError.invalidAnchor }
            single=days
            for range in ranges {
                guard range.first.granule.kind == .day,range.first.calendarSystem == p.days[0].date.calendarSystem
                else { throw GraphicsError.invalidAnchor }
                for day in visible where try range.contains(day) { ranged.insert(day) }
            }
        case let .annotation(values):
            guard Set(values.keys).isSubset(of:visible) else { throw GraphicsError.invalidAnchor }
            guard values.values.allSatisfy({$0.count<=f.layout.annotationCapacity}) else { throw GraphicsError.annotationOverflow }
            marks=values
        case let .content(values):
            guard profile == .dayFolio || profile == .weekGrid else { throw GraphicsError.unsupportedMode }
            guard Set(values.keys).isSubset(of:visible) else { throw GraphicsError.invalidAnchor }
            let maxLines=profile == .dayFolio ? 3 : 2
            guard values.values.allSatisfy({$0.count<=maxLines && $0.allSatisfy{ !$0.isEmpty }}) else { throw GraphicsError.invalidText }
            contents=values
        }
        var elements=[b.surface(Rect(x:0,y:0,width:size.width,height:size.height),role:.surface,fill:theme.paper)]
        if let heading=layout.heading {
            elements.append(try b.label(p.title,in:heading,role:.periodTitle,size:f.type.title,color:theme.ink,display:true))
        }
        if let box=layout.weekIdentity,let label=p.isoWeekLabel {
            elements.append(try b.label(label,in:box,role:.weekIdentity,anchor:p.isoWeek,size:f.type.subtitle,color:theme.muted))
        }
        if let divider=layout.divider {
            elements.append(b.surface(divider,role:.cellDivider,fill:theme.rule))
        }
        // One contiguous run per visual direction, with clipping to visible days.
        var i=0
        while i<p.days.count {
            guard ranged.contains(p.days[i].date) else { i+=1; continue }
            let start=i
            i+=1
            while i<p.days.count && ranged.contains(p.days[i].date) { i+=1 }
            let first=layout.panels[start].face,last=layout.panels[i-1].face, inset=f.space.xs/4
            elements.append(b.surface(Rect(x:first.x+inset,y:first.y+inset,width:last.x+last.width-first.x-2*inset,
                height:last.y+last.height-first.y-2*inset),role:.highlightRange,fill:theme.accentSoft,
                stroke:theme.accent,radius:f.radius.small))
        }
        for (index,d) in p.days.enumerated() {
            let box=layout.panels[index], face=box.face
            if single.contains(d.date) {
                let k=f.space.xs
                elements.append(b.surface(Rect(x:face.x+k,y:face.y+k,width:face.width-2*k,height:face.height-2*k),
                    role:.highlightSingle,anchor:d.date,fill:theme.accentSoft,stroke:theme.accent,radius:f.radius.small))
            }
            if !layout.dayPresentation {
                let k=f.space.xs/4
                elements.append(b.surface(Rect(x:face.x+k,y:face.y+k,width:face.width-2*k,height:face.height-2*k),
                    role:.cellDivider,anchor:d.date,stroke:theme.rule,radius:f.radius.small))
            }
            let weekday=isDay ? d.labels.weekdayLong : d.labels.weekdayShort
            let month=isDay ? d.labels.monthYear : d.labels.monthShort
            elements.append(try b.label(weekday,in:box.weekday,role:.weekdayLabel,anchor:d.date,
                size:box.weekdaySize,color:theme.muted,centered:box.centered))
            elements.append(try b.label(d.labels.number,in:box.number,role:.dayNumber,anchor:d.date,
                size:box.numberSize,color:d.muted ? theme.muted : theme.ink,display:true,centered:box.centered))
            elements.append(try b.label(month,in:box.month,role:.dateMonthLabel,anchor:d.date,
                size:box.monthSize,color:theme.muted,centered:box.centered))
            let supplied=marks[d.date] ?? []
            for (j,mark) in supplied.enumerated() {
                elements.append(try b.annotation(mark,at:face,ordinal:j,count:supplied.count,anchor:d.date))
            }
            if let lines=contents[d.date],!lines.isEmpty,let body=box.body {
                var y=body.y
                for (j,line) in lines.enumerated() {
                    let editorialHeading=profile == .dayFolio && j == 0
                    let size=editorialHeading ? f.type.period : profile == .dayFolio ? f.type.body : f.type.caption
                    let height=size*1.5
                    guard y+height<=body.y+body.height else { throw GraphicsError.invalidViewport }
                    elements.append(try b.label(line,in:Rect(x:body.x,y:y,width:body.width,height:height),
                        role:.contentBody,anchor:d.date,size:size,color:theme.ink,display:editorialHeading))
                    y += height + (editorialHeading ? f.space.sm : 0)
                }
            }
        }
        return TemporalScene(size:size,title:p.title,elements:elements)
    }
}
