import TemporalCore
import TemporalFoundation
import TemporalDesign

/// Draws a solved day or week sheet (TG11) in a theme: image zone (placeholder
/// or month artwork of the sheet's artwork month), fields, hairlines, writing
/// lines, texts and marks. Every day number carries the full date as its
/// accessible name, holidays included.
public struct DayWeekSheetRenderer: Sendable {
    public let tokens: DesignTokens
    public let measurer: any SheetTextMeasurer
    public init(tokens: DesignTokens,measurer: any SheetTextMeasurer) {
        self.tokens = tokens; self.measurer = measurer
    }

    public func scene(_ layout: DayWeekSheetLayout,theme name: ThemeName,artwork: SheetArtwork? = nil) throws -> TemporalScene {
        let theme = try tokens.theme(name), f = try tokens.foundation(for:name)
        let g = layout.geometry, sheet = layout.sheet
        var elements = [SceneElement(role:.surface,primitive:.rect(Rect(x:0,y:0,width:g.size.width,height:g.size.height),
                                                                    fill:theme.paper,stroke:nil,strokeWidth:0,radius:0))]
        if let zone = g.image {
            guard let paper = SheetColor(hex:theme.paper) else { throw GraphicsError.invalidText }
            let painter = SheetDecorationPainter(geometry:nil,unit:g.u,labelSize:max(6,0.56*g.u/0.728),month:sheet.artworkMonth,
                                                 paper:paper,muted:theme.muted,labelFace:g.faces.weekNumber,measurer:measurer,
                                                 artwork:artwork.map { [zone.kind:$0] } ?? [:])
            elements += try painter.image(zone)
        } else if artwork != nil { throw GraphicsError.unsupportedMode }
        for field in g.fields {
            switch g.fieldStyle {
            case .surface:
                elements.append(SceneElement(role:.cellSurface,anchor:field.day,primitive:.rect(field.rect,fill:theme.missing,stroke:nil,
                                                                                             strokeWidth:0,radius:f.radius.small)))
            case .rule:
                elements.append(SceneElement(role:.cellDivider,anchor:field.day,primitive:.rect(
                    Rect(x:field.rect.x,y:field.rect.y,width:field.rect.width,height:f.stroke.hairline),
                    fill:theme.rule,stroke:nil,strokeWidth:0,radius:0)))
            }
        }
        for rule in g.rules {
            let r = rule.height == 0 ? Rect(x:rule.x,y:rule.y-f.stroke.hairline/2,width:rule.width,height:f.stroke.hairline)
                                     : Rect(x:rule.x-f.stroke.hairline/2,y:rule.y,width:f.stroke.hairline,height:rule.height)
            elements.append(SceneElement(role:.cellDivider,primitive:.rect(r,fill:theme.rule,stroke:nil,strokeWidth:0,radius:0)))
        }
        // Writing lines: lighter than the rules, dotted feel through a thin hairline.
        if let paper = SheetColor(hex:theme.paper), let rule = SheetColor(hex:theme.rule) {
            let line = rule.mix(paper,0.45).hex
            for l in g.noteLines {
                elements.append(SceneElement(role:.cellDivider,primitive:.rect(Rect(x:l.x,y:l.y-f.stroke.hairline/2,width:l.width,
                                                                                    height:f.stroke.hairline),
                                                                               fill:line,stroke:nil,strokeWidth:0,radius:0)))
            }
        }
        for t in g.texts {
            let color = switch t.tone { case .ink: theme.ink; case .muted: theme.muted; case .warm: theme.warmInk }
            elements.append(SceneElement(role:t.role,anchor:t.anchor,primitive:.text(t.value,x:t.x,baseline:t.baseline,
                                         style:TextStyle(fontFamily:t.face,size:t.fontSize,color:color)),accessibilityLabel:t.label))
        }
        for m in g.marks {
            elements.append(SheetMarkGlyph.element(m.mark,date:m.date,cx:m.cx,cy:m.cy,r:m.r,theme:theme))
        }
        return TemporalScene(size:g.size,title:sheet.accessibleTitle,elements:elements)
    }
}
