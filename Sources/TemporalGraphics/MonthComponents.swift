import TemporalCore
import TemporalDesign

/// Semantic component builders. Each visual mark has a catalogue role;
/// token resolution and bounds checks are shared rather than embedded in SVG.
struct MonthComponents {
    let f: DesignTokens.FoundationTokens
    let theme: DesignTokens.Theme
    let measurer: any TextMeasurer

    func surface(_ box: Rect,role: ComponentRole,anchor: CivilDate? = nil,
                 fill: String? = nil,stroke: String? = nil,radius: Double = 0) -> SceneElement {
        SceneElement(role:role,anchor:anchor,primitive:.rect(box,fill:fill,stroke:stroke,
                     strokeWidth:stroke == nil ? 0 : f.stroke.hairline,radius:radius))
    }
    func label(_ value: String,in box: Rect,role: ComponentRole,anchor: CivilDate? = nil,
               size: Double,color: String,display: Bool = false,centered: Bool = false) throws -> SceneElement {
        guard !value.isEmpty, value.utf8.count <= 4096,
              !value.unicodeScalars.contains(where: { $0.value < 32 || (0x7f...0x9f).contains($0.value) || $0.value == 0xfffe || $0.value == 0xffff })
        else { throw GraphicsError.invalidText }
        let style = TextStyle(fontFamily:display ? theme.fontDisplay : theme.fontText,size:size,color:color)
        let metrics = try measurer.measure(value,style:style)
        guard [metrics.width,metrics.ascent,metrics.descent].allSatisfy({$0.isFinite && $0 >= 0}),
              metrics.width <= box.width, metrics.ascent + metrics.descent <= box.height,
              size >= f.type.minimum else { throw GraphicsError.textDoesNotFit }
        let x = box.x + (centered ? (box.width-metrics.width)/2 : 0)
        return SceneElement(role:role,anchor:anchor,primitive:.text(value,x:x,baseline:box.y+metrics.ascent,style:style))
    }
    func annotation(_ mark: AnnotationMark,at box: Rect,ordinal: Int,anchor: CivilDate) throws -> SceneElement {
        let radius = f.space.xs/2
        let x = box.x + f.layout.contentInset + radius + Double(ordinal)*(2*radius+f.space.xs)
        let y = box.y + box.height - f.layout.contentInset - radius
        guard x+radius <= box.x+box.width-f.layout.contentInset else { throw GraphicsError.annotationOverflow }
        let color: String
        switch mark {
        case .accent: color = theme.accent
        case .warm: color = theme.warm
        case .secondary: color = theme.secondary
        }
        return SceneElement(role:.annotationDot,anchor:anchor,primitive:.circle(x:x,y:y,radius:radius,fill:color))
    }
}
