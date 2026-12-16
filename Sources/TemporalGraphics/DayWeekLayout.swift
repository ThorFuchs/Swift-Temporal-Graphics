import TemporalDesign

/// Measured component regions independent of theme and content mode.
struct DayWeekLayout {
    struct Panel {
        let face,weekday,number,month: Rect
        let body: Rect?
        let numberSize,weekdaySize,monthSize: Double
        let centered: Bool
    }
    let heading: Rect?
    let weekIdentity: Rect?
    let divider: Rect?
    let panels: [Panel]
    let dayPresentation: Bool
    let vertical: Bool

    init(profile: DayWeekProfile,orientation: WeekStripOrientation,size: Size,
         tokens f: DesignTokens.FoundationTokens,hasWeekIdentity: Bool) throws {
        guard [size.width,size.height].allSatisfy({$0.isFinite && $0>0 && $0<=100_000})
        else { throw GraphicsError.invalidViewport }
        guard profile == .weekStrip || orientation == .horizontal else { throw GraphicsError.unsupportedMode }
        let margin=f.layout.margin, inset=f.space.md, gap=f.space.sm
        let w=size.width-2*margin, h=size.height-2*margin
        guard w>0,h>0 else { throw GraphicsError.invalidViewport }
        dayPresentation = profile == .dayCard || profile == .dayFolio
        vertical = profile == .weekStrip && orientation == .vertical
        if dayPresentation {
            heading=nil; weekIdentity=nil
            let fw=profile == .dayCard ? w : (w-f.space.lg)/3
            let face=Rect(x:margin,y:margin,width:fw,height:h)
            let hero=profile == .dayCard ? 2*f.type.hero : 1.5*f.type.hero
            let ms=f.type.period, ws=f.type.period
            let month=Rect(x:face.x+inset,y:face.y+inset,width:fw-2*inset,height:ms*1.5)
            let number=Rect(x:month.x,y:month.y+month.height+gap,width:month.width,height:hero*1.5)
            let weekday=Rect(x:month.x,y:number.y+number.height+gap,width:month.width,height:ws*1.5)
            guard month.width>=hero*2, weekday.y+weekday.height+f.space.xl<=face.y+face.height
            else { throw GraphicsError.invalidViewport }
            var body: Rect?=nil
            if profile == .dayFolio {
                let x=face.x+face.width+f.space.lg
                divider=Rect(x:x-f.space.lg/2,y:margin,width:f.stroke.hairline,height:h)
                body=Rect(x:x+inset,y:margin+inset,width:margin+w-x-2*inset,height:h-2*inset)
                guard let body,body.width>=f.type.body*8,body.height>=3*f.type.body*1.5 else { throw GraphicsError.invalidViewport }
            } else { divider=nil }
            panels=[Panel(face:face,weekday:weekday,number:number,month:month,body:body,
                          numberSize:hero,weekdaySize:ws,monthSize:ms,centered:true)]
        } else {
            divider=nil
            heading=Rect(x:margin,y:margin,width:w,height:f.type.title*1.5)
            // Reserved even for display weeks, so adding an ISO identity
            // cannot shift day cells.
            weekIdentity=hasWeekIdentity ? Rect(x:margin,y:margin+f.type.title*1.5+f.space.xs,
                width:w,height:f.type.subtitle*1.5) : nil
            let top=margin+f.layout.header
            let avail=size.height-top-f.layout.footer
            let fw=vertical ? w : (w-6*gap)/7
            let fh=vertical ? (avail-6*gap)/7 : avail
            let num=f.type.title, ws=f.type.subtitle, ms=f.type.weekday
            guard fw-2*inset>=2*num,fh>0 else { throw GraphicsError.invalidViewport }
            var result: [Panel]=[]
            for i in 0..<7 {
                let face=Rect(x:margin+(vertical ? 0 : Double(i)*(fw+gap)),
                              y:top+(vertical ? Double(i)*(fh+gap) : 0),width:fw,height:fh)
                let weekday=Rect(x:face.x+inset,y:face.y+inset,width:fw-2*inset,height:ws*1.5)
                let number=Rect(x:weekday.x,y:weekday.y+weekday.height+f.space.xs,width:weekday.width,height:num*1.5)
                let month=Rect(x:weekday.x,y:number.y+number.height+f.space.xs,width:weekday.width,height:ms*1.5)
                let markTop=face.y+face.height-f.space.sm-2*f.space.xs
                guard month.y+month.height+f.space.xs<=markTop else { throw GraphicsError.invalidViewport }
                var body: Rect?=nil
                if profile == .weekGrid {
                    let y=month.y+month.height+gap
                    body=Rect(x:weekday.x,y:y,width:weekday.width,height:face.y+face.height-inset-y)
                    guard let body,body.height>=2*f.type.caption*1.5 else { throw GraphicsError.invalidViewport }
                }
                result.append(Panel(face:face,weekday:weekday,number:number,month:month,body:body,
                                    numberSize:num,weekdaySize:ws,monthSize:ms,centered:true))
            }
            panels=result
        }
    }
}
