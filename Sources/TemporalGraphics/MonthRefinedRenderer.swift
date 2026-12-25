import TemporalCore
import TemporalDesign

/// How far a month goes beyond the plain grid.
public enum MonthFinish: String, Sendable, CaseIterable {
    /// Every day in its own frame, one supplied line per line, ranges as filled cells.
    case plain
    /// Weeks between hairlines, entries on soft chips that break and end with an ellipsis, ranges as bars in their
    /// own colours, single days as a filled disc. The cells stay where the plain month has them.
    case refined
}

extension MonthRenderer {
    /// A month sheet in one of the finishes. The refined one reports entries that it had to shorten in the
    /// accessibility label of the shortened text, which always holds the whole entry.
    public func scene(projection: MonthProjection,profile: MonthProfile,mode: MonthContentMode,
                      theme name: ThemeName,size: Size,finish: MonthFinish) throws -> TemporalScene {
        guard finish == .refined, profile == .folio else {
            return try scene(projection:projection,profile:profile,mode:mode,theme:name,size:size)
        }
        let theme = try tokens.theme(name), f = try tokens.foundation(for:name)
        let grid = try PeriodGrid(size:size,rows:projection.rows,tokens:f,profile:profile)
        let builder = MonthComponents(f:f,theme:theme,measurer:measurer)
        let days = Set(projection.cells.compactMap { if case let .day(date) = $0 { date } else { nil } })
        var selected: Set<CivilDate> = [], ranges: [CivilDateRange] = []
        var annotations: [CivilDate:[AnnotationMark]] = [:], bodies: [CivilDate:String] = [:]
        switch mode {
        case .structure: break
        case let .highlight(singles,spans):
            guard singles.isSubset(of:days), spans.allSatisfy({
                $0.first.granule.kind == .day && $0.first.calendarSystem == projection.month.calendarSystem
            }) else { throw GraphicsError.invalidAnchor }
            (selected,ranges) = (singles,spans)
        case let .annotation(values):
            guard Set(values.keys).isSubset(of:days) else { throw GraphicsError.invalidAnchor }
            guard values.values.allSatisfy({ $0.count <= f.layout.annotationCapacity }) else { throw GraphicsError.annotationOverflow }
            annotations = values
        case let .content(values):
            guard Set(values.keys).isSubset(of:days) else { throw GraphicsError.invalidAnchor }
            bodies = values
        }

        let inset = f.space.sm, disc = f.type.subtitle*1.6
        var elements = [builder.surface(Rect(x:0,y:0,width:size.width,height:size.height),role:.surface,fill:theme.paper)]
        elements.append(try builder.label(projection.title,in:Rect(x:grid.header.x+inset,y:grid.header.y,width:grid.header.width-inset,height:grid.header.height),
                                          role:.periodTitle,size:f.type.title,color:theme.ink,display:true))
        for (i,label) in projection.weekdayLabels.enumerated() {
            let cell = grid.cells[i]
            elements.append(try builder.label(label,in:Rect(x:cell.x+inset,y:grid.weekdayBand.y,width:cell.width-inset,height:grid.weekdayBand.height),
                                              role:.weekdayLabel,size:f.type.weekday,color:theme.muted))
        }
        for row in 0..<grid.rows {
            elements.append(builder.surface(Rect(x:grid.header.x,y:grid.cells[row*7].y,width:grid.header.width,height:f.stroke.hairline),
                                            role:.cellDivider,fill:theme.rule))
        }
        for (i,cell) in projection.cells.enumerated() {
            let box = grid.cells[i]
            guard case let .day(date) = cell, case let .day(_,_,number) = date.granule else {
                elements.append(builder.surface(box,role:.emptyPadding)); continue
            }
            let isSelected = selected.contains(date)
            let circle = Rect(x:box.x+f.space.xs,y:box.y+f.space.xs,width:disc,height:disc)
            if isSelected {
                elements.append(builder.surface(circle,role:.highlightSingle,anchor:date,fill:theme.accent,radius:disc/2))
            }
            let color = isSelected ? theme.onAccent : projection.mutedDates.contains(date) ? theme.muted : theme.ink
            let (style,metrics) = try builder.measured(String(number),size:f.type.subtitle,color:color,display:isSelected)
            guard metrics.width <= disc else { throw GraphicsError.textDoesNotFit }
            let x = isSelected ? circle.x+(disc-metrics.width)/2 : box.x+inset
            elements.append(SceneElement(role:.dayNumber,anchor:date,primitive:.text(String(number),x:x+metrics.leadingOverhang,
                            baseline:circle.y+(disc+metrics.ascent-metrics.descent)/2,style:style)))
            let marks = annotations[date] ?? []
            for (j,mark) in marks.enumerated() {
                elements.append(try builder.annotation(mark,at:box,ordinal:j,count:marks.count,anchor:date))
            }
            if let body = bodies[date], !body.isEmpty {
                elements += try chip(body,on:date,in:Rect(x:box.x+f.space.xs,y:circle.y+disc+f.space.xs/2,width:box.width-2*f.space.xs,
                                                          height:box.height-disc-2.5*f.space.xs),builder:builder,theme:theme,f:f)
            }
        }
        elements += try bars(ranges,projection:projection,grid:grid,top:f.space.xs+disc+f.space.xs/2,builder:builder,theme:theme,f:f)
        return TemporalScene(size:size,title:projection.title,elements:elements)
    }

    /// Supplied lines on one soft chip. Long ones go on in the next line as long as there is room.
    private func chip(_ body: String,on date: CivilDate,in room: Rect,builder: MonthComponents,theme: DesignTokens.Theme,
                      f: DesignTokens.FoundationTokens) throws -> [SceneElement] {
        let size = f.type.caption, line = size*1.3, pad = f.space.xs
        let width = room.width-2*pad, most = Int((room.height-pad)/line)
        guard most >= 1 else { throw GraphicsError.invalidViewport }
        func fits(_ text: String) throws -> Bool { try builder.measured(text,size:size,color:theme.accentInk,display:false).metrics.width <= width }
        var lines: [String] = [], cut = false
        for supplied in body.split(separator:"\n",omittingEmptySubsequences:false) {
            guard !supplied.isEmpty else { throw GraphicsError.invalidText }
            var current = ""
            for word in supplied.split(separator:" ").map(String.init) {
                if try fits(current.isEmpty ? word : current+" "+word) { current += (current.isEmpty ? "" : " ")+word; continue }
                if !current.isEmpty { lines.append(current) }
                current = word
                while try current.count > 4 && !fits(current) {
                    var head = current.count-2
                    while head > 2, try !fits(current.prefix(head)+"-") { head -= 1 }
                    lines.append(current.prefix(head)+"-")
                    current = String(current.dropFirst(head))
                }
            }
            if !current.isEmpty { lines.append(current) }
        }
        if lines.count > most {
            cut = true
            lines = Array(lines.prefix(most))
            while lines[most-1].count > 1, try !fits(lines[most-1]+"…") { lines[most-1].removeLast() }
            lines[most-1] += "…"
        }
        let box = Rect(x:room.x,y:room.y,width:room.width,height:Double(lines.count)*line+pad)
        var out = [builder.surface(box,role:.cellSurface,anchor:date,fill:theme.accentSoft,radius:min(f.radius.small,line/3))]
        for (i,text) in lines.enumerated() {
            let (style,metrics) = try builder.measured(text,size:size,color:theme.accentInk,display:false)
            let middle = box.y+pad/2+(Double(i)+0.5)*line
            out.append(SceneElement(role:.contentBody,anchor:date,primitive:.text(text,x:box.x+pad+metrics.leadingOverhang,
                       baseline:middle+(metrics.ascent-metrics.descent)/2,style:style),accessibilityLabel:cut && i == 0 ? body : nil))
        }
        return out
    }

    /// One bar per range and week. Ranges that share a day lie under each other; neighbours differ in colour.
    private func bars(_ ranges: [CivilDateRange],projection: MonthProjection,grid: PeriodGrid,top: Double,builder: MonthComponents,
                      theme: DesignTokens.Theme,f: DesignTokens.FoundationTokens) throws -> [SceneElement] {
        let colors = [theme.accent,theme.warm,theme.secondary]
        var lanes: [[ClosedRange<Int>]] = [], out: [SceneElement] = []
        let covered = try ranges.map { range in
            try projection.cells.indices.filter { if case let .day(day) = projection.cells[$0] { try range.contains(day) } else { false } }
        }
        let height = f.type.caption*0.9
        for (i,cells) in covered.enumerated() {
            guard let first = cells.first, let last = cells.last else { continue }
            let lane = lanes.firstIndex { $0.allSatisfy { !$0.overlaps(first...last) } } ?? lanes.count
            if lane == lanes.count { lanes.append([]) }
            lanes[lane].append(first...last)
            let y = top+Double(lane)*(height+f.space.xs/2)
            guard y+height <= grid.cells[0].height else { throw GraphicsError.annotationOverflow }
            // The range may begin or end in another month. Then its bar runs to the edge of the cell.
            func holds(_ index: Int,_ date: CivilDate) -> Bool { if case let .day(day) = projection.cells[index] { day == date } else { false } }
            let begins = holds(first,ranges[i].first), ends = holds(last,ranges[i].last)
            for row in (first/7)...(last/7) {
                let from = max(first,row*7), to = min(last,row*7+6)
                let a = grid.cells[from], b = grid.cells[to]
                let left = from == first && begins ? f.space.xs : 0, right = to == last && ends ? f.space.xs : 0
                let bar = Rect(x:a.x+left,y:a.y+y,width:b.x+b.width-a.x-left-right,height:height)
                let color = colors[i%colors.count], round = height/2
                guard case let .day(anchor) = projection.cells[from] else { continue }
                out.append(builder.surface(bar,role:.highlightRange,anchor:anchor,fill:color,radius:round))
                // Where the range goes on, the end is square.
                if left == 0 || from != first {
                    out.append(builder.surface(Rect(x:bar.x,y:bar.y,width:round,height:height),role:.highlightRange,anchor:anchor,fill:color))
                }
                if right == 0 || to != last {
                    out.append(builder.surface(Rect(x:bar.x+bar.width-round,y:bar.y,width:round,height:height),role:.highlightRange,anchor:anchor,fill:color))
                }
            }
        }
        return out
    }
}
