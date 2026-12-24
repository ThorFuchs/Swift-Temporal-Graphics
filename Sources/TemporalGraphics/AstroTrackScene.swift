import TemporalCore
import TemporalDesign
import TemporalFoundation

/// Layout-only data contract. The graphics target does not import astronomy or
/// its resource catalogs. The optional adapter resolves domain identities.
public enum AstroVisualTrack: Int, CaseIterable, Hashable, Sendable {
    case lunar,orbit,iau,tropical,faganBradley,lahiri
}

public struct AstroVisualMark: Hashable, Sendable {
    public let track: AstroVisualTrack
    public let day: CivilDate
    public let label,shortLabel,sourceTime: String
    public let symbol: String?
    public init(track: AstroVisualTrack,day: CivilDate,label: String,shortLabel: String,
                sourceTime: String,symbol: String?) {
        self.track=track;self.day=day;self.label=label;self.shortLabel=shortLabel
        self.sourceTime=sourceTime;self.symbol=symbol
    }
}
public struct AstroVisualModel: Sendable {
    public let year: Int
    public let month: Int?
    public let title,subtitle,footer: String
    public let tracks: [AstroVisualTrack]
    public let headings: [AstroVisualTrack:String]
    public let marks: [AstroVisualMark]
    public init(year: Int,month: Int?,title: String,subtitle: String,footer: String,
                tracks: [AstroVisualTrack],headings: [AstroVisualTrack:String],marks: [AstroVisualMark]) {
        self.year=year;self.month=month;self.title=title;self.subtitle=subtitle;self.footer=footer
        self.tracks=tracks;self.headings=headings;self.marks=marks
    }
}
public enum AstroVisualError: Error, Equatable, Sendable { case invalidModel, overflow, textOverflow(String) }

/// Common typography and glyph component. Ink and typographic bounds are
/// checked before placing any scene element. No guessed character widths.
private struct AstroSceneBuilder {
    let theme: DesignTokens.Theme
    let atlas: DesignTokens
    let layout: AstroVisualTokens
    let measurer: any TextMeasurer
    var elements: [SceneElement]=[]

    mutating func rect(_ r: Rect,fill: String?,stroke: String?=nil,role: ComponentRole = .surface) {
        elements.append(.init(role:role,primitive:.rect(r,fill:fill,stroke:stroke,
                         strokeWidth:stroke == nil ? 0 : atlas.foundation.stroke.hairline,radius:0)))
    }
    mutating func text(_ value: String,in r: Rect,size: Double,role: ComponentRole,
                       color: String,display: Bool=false,symbol: Bool=false,center: Bool=false,
                       anchor: CivilDate?=nil) throws {
        let style=TextStyle(fontFamily:symbol ? AstroVisualTokens.symbolFontFamily :
                                (display ? theme.fontDisplay : theme.fontText),size:size,color:color)
        let m=try measurer.measure(value,style:style)
        guard m.width.isFinite,m.ascent.isFinite,m.descent.isFinite,m.leadingOverhang.isFinite,
              m.width>=0,m.ascent>=0,m.descent>=0,m.leadingOverhang>=0,
              m.width<=r.width+1e-8,m.ascent+m.descent<=r.height+1e-8 else { throw AstroVisualError.textOverflow(value) }
        let x=r.x+(center ? (r.width-m.width)/2 : 0)+m.leadingOverhang
        let baseline=r.y+(r.height-m.ascent-m.descent)/2+m.ascent
        elements.append(.init(role:role,anchor:anchor,primitive:.text(value,x:x,baseline:baseline,style:style)))
    }
    mutating func glyph(_ mark: AstroVisualMark,in rect: Rect) throws {
        if let symbol=mark.symbol {
            try text(symbol,in:rect,size:layout.glyphSize,role:.astroEventGlyph,color:theme.ink,symbol:true,center:true,anchor:mark.day)
        }
    }
}

public struct AstroTrackRenderer: Sendable {
    public let tokens: DesignTokens
    public let measurer: any TextMeasurer
    public init(tokens: DesignTokens,measurer: any TextMeasurer) { self.tokens=tokens;self.measurer=measurer }

    private func validate(_ model: AstroVisualModel) throws {
        guard !model.title.isEmpty,!model.subtitle.isEmpty,!model.footer.isEmpty,
              (2001...2050).contains(model.year),Set(model.tracks).count==model.tracks.count,
              model.tracks.allSatisfy({model.headings[$0] != nil}) else { throw AstroVisualError.invalidModel }
        for mark in model.marks {
            guard case let .day(y,m,_) = mark.day.granule,y==model.year,
                  model.month.map({$0==m}) ?? true,model.tracks.contains(mark.track),
                  !mark.label.isEmpty,!mark.shortLabel.isEmpty,!mark.sourceTime.isEmpty
            else { throw AstroVisualError.invalidModel }
        }
    }
    private func dayNumber(_ date: CivilDate) throws -> String {
        guard case let .day(_,_,d)=date.granule else { throw AstroVisualError.invalidModel }
        return String(d)
    }

    public func annual(_ model: AstroVisualModel,bridge: CalendarBridge,theme name: ThemeName) throws -> TemporalScene {
        try validate(model)
        guard model.month == nil, model.tracks == AstroVisualTrack.allCases else { throw AstroVisualError.invalidModel }
        let t=try tokens.theme(name),f=try tokens.foundation(for:name),l=AstroVisualTokens(atlas:tokens)
        let size=Size(width:l.annualWidth,height:l.annualHeight)
        var b=AstroSceneBuilder(theme:t,atlas:tokens,layout:l,measurer:measurer)
        b.rect(Rect(x:0,y:0,width:size.width,height:size.height),fill:t.paper)
        let margin=l.margin, width=size.width-2*margin
        try b.text(model.title,in:Rect(x:margin,y:margin,width:width,height:f.space.xxl),size:f.type.title,role:.periodTitle,color:t.ink,display:true)
        try b.text(model.subtitle,in:Rect(x:margin,y:margin+f.space.xxl,width:width,height:f.space.lg),size:f.type.subtitle,role:.astroLegend,color:t.muted)
        let widths:[Double]=[132,334,190,142,150,158,158]
        var x=[margin]
        for w in widths { x.append(x.last!+w) }
        let top=l.headerHeight+margin
        for (i,track) in model.tracks.enumerated() {
            try b.text(model.headings[track]!,in:Rect(x:x[i+1]+l.gap,y:top-f.space.xl,width:widths[i+1]-2*l.gap,height:f.space.xl),
                       size:f.type.weekday,role:.astroTrackHeading,color:t.ink)
        }
        for month in 1...12 {
            let y=top+Double(month-1)*l.rowHeight
            let monthDate=try CivilDate(calendarSystem:.gregorianISO,granule:.month(year:model.year,month:month))
            b.rect(Rect(x:margin,y:y,width:width,height:f.stroke.hairline),fill:t.rule,role:.astroTrackRule)
            try b.text(bridge.monthName(monthDate),in:Rect(x:margin,y:y,width:widths[0]-l.gap,height:l.rowHeight),
                       size:f.type.body,role:.astroMonthLabel,color:t.ink,anchor:monthDate)
            for (i,track) in model.tracks.enumerated() {
                let events=model.marks.filter { mark in
                    guard case let .day(_,m,_) = mark.day.granule else { return false }
                    return mark.track==track && m==month
                }
                guard events.count<=5 else { throw AstroVisualError.overflow }
                let left=x[i+1]+l.gap,w=widths[i+1]-2*l.gap
                if track == .lunar {
                    let slot=w/5
                    for (j,mark) in events.enumerated() {
                        let cx=left+Double(j)*slot
                        try b.glyph(mark,in:Rect(x:cx,y:y+f.space.xs,width:slot,height:28))
                        try b.text(dayNumber(mark.day),in:Rect(x:cx,y:y+32,width:slot,height:20),size:f.type.smallDay,
                                   role:.astroEventDate,color:t.muted,center:true,anchor:mark.day)
                    }
                } else {
                    guard events.count<=2 else { throw AstroVisualError.overflow }
                    for (j,mark) in events.enumerated() {
                        let cy=y+(events.count==1 ? 12 : Double(j)*26)
                        if mark.symbol != nil { try b.glyph(mark,in:Rect(x:left,y:cy,width:30,height:30)) }
                        let shift=mark.symbol == nil ? 0.0 : 32.0
                        let label=try dayNumber(mark.day)+"  "+mark.shortLabel
                        try b.text(label,in:Rect(x:left+shift,y:cy,width:w-shift,height:28),size:f.type.caption,
                                   role:.astroEventLabel,color:t.ink,anchor:mark.day)
                    }
                }
            }
        }
        let end=top+12*l.rowHeight
        b.rect(Rect(x:margin,y:end,width:width,height:f.stroke.hairline),fill:t.rule,role:.astroTrackRule)
        try b.text(model.footer,in:Rect(x:margin,y:end+f.space.sm,width:width,height:f.space.lg),
                   size:f.type.caption,role:.astroLegend,color:t.muted)
        return TemporalScene(size:size,title:model.title,elements:b.elements)
    }

    public func agenda(_ model: AstroVisualModel,bridge: CalendarBridge,theme name: ThemeName) throws -> TemporalScene {
        try validate(model)
        guard model.month != nil,!model.marks.isEmpty else { throw AstroVisualError.invalidModel }
        let t=try tokens.theme(name),f=try tokens.foundation(for:name),l=AstroVisualTokens(atlas:tokens)
        let top=l.headerHeight, height=top+Double(model.marks.count)*l.agendaRowHeight+l.margin+f.space.lg
        let size=Size(width:l.agendaWidth,height:height)
        let margin=l.margin,width=size.width-2*margin
        var b=AstroSceneBuilder(theme:t,atlas:tokens,layout:l,measurer:measurer)
        b.rect(Rect(x:0,y:0,width:size.width,height:size.height),fill:t.paper)
        try b.text(model.title,in:Rect(x:margin,y:margin,width:width,height:f.space.xxl),size:f.type.title,role:.periodTitle,color:t.ink,display:true)
        try b.text(model.subtitle,in:Rect(x:margin,y:margin+f.space.xxl,width:width,height:f.space.lg),size:f.type.subtitle,role:.astroLegend,color:t.muted)
        for (i,mark) in model.marks.enumerated() {
            let y=top+Double(i)*l.agendaRowHeight
            b.rect(Rect(x:margin,y:y,width:width,height:f.stroke.hairline),fill:t.rule,role:.astroTrackRule)
            let labels=try bridge.dayLabels(mark.day)
            try b.text(labels.number,in:Rect(x:margin,y:y+4,width:60,height:38),size:f.type.period,role:.astroEventDate,color:t.ink,anchor:mark.day)
            try b.text(labels.weekdayShort,in:Rect(x:margin,y:y+37,width:68,height:22),size:f.type.caption,role:.astroEventDate,color:t.muted,anchor:mark.day)
            try b.glyph(mark,in:Rect(x:margin+76,y:y+8,width:48,height:48))
            try b.text(mark.label,in:Rect(x:margin+136,y:y+4,width:328,height:34),size:f.type.body,role:.astroEventLabel,color:t.ink,anchor:mark.day)
            try b.text(model.headings[mark.track]!,in:Rect(x:margin+136,y:y+32,width:328,height:25),size:f.type.caption,role:.astroLegend,color:t.muted,anchor:mark.day)
            try b.text(mark.sourceTime,in:Rect(x:margin+472,y:y+8,width:168,height:48),size:f.type.caption,role:.astroSourceTime,color:t.muted,anchor:mark.day)
        }
        let end=top+Double(model.marks.count)*l.agendaRowHeight
        b.rect(Rect(x:margin,y:end,width:width,height:f.stroke.hairline),fill:t.rule,role:.astroTrackRule)
        try b.text(model.footer,in:Rect(x:margin,y:end+f.space.sm,width:width,height:f.space.lg),size:f.type.caption,role:.astroLegend,color:t.muted)
        return TemporalScene(size:size,title:model.title,elements:b.elements)
    }
}
