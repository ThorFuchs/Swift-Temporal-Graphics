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
    /// The style and the checked metrics of one line of text.
    func measured(_ value: String,size: Double,color: String,display: Bool) throws -> (style: TextStyle,metrics: TextMetrics) {
        guard !value.isEmpty, value.utf8.count <= 4096,
              !value.unicodeScalars.contains(where: { $0.value < 32 || (0x7f...0x9f).contains($0.value) || $0.value == 0xfffe || $0.value == 0xffff })
        else { throw GraphicsError.invalidText }
        let style = TextStyle(fontFamily:display ? theme.fontDisplay : theme.fontText,size:size,color:color)
        let metrics = try measurer.measure(value,style:style)
        guard [metrics.width,metrics.ascent,metrics.descent,metrics.leadingOverhang].allSatisfy({$0.isFinite && $0 >= 0}),
              metrics.leadingOverhang <= metrics.width, size >= f.type.minimum else { throw GraphicsError.textDoesNotFit }
        return (style,metrics)
    }
    func label(_ value: String,in box: Rect,role: ComponentRole,anchor: CivilDate? = nil,
               size: Double,color: String,display: Bool = false,centered: Bool = false) throws -> SceneElement {
        let (style,metrics) = try measured(value,size:size,color:color,display:display)
        guard metrics.width <= box.width, metrics.ascent + metrics.descent <= box.height else { throw GraphicsError.textDoesNotFit }
        let x = box.x + metrics.leadingOverhang + (centered ? (box.width-metrics.width)/2 : 0)
        return SceneElement(role:role,anchor:anchor,primitive:.text(value,x:x,baseline:box.y+metrics.ascent,style:style))
    }
    /// One supplied marker maps to one distinct geometry, not only a color.
    func annotation(_ mark: AnnotationMark,at box: Rect,ordinal: Int,count: Int,anchor: CivilDate,compact: Bool = false) throws -> SceneElement {
        let r = compact ? f.space.xs/2 : f.space.xs
        let span = Double(count)*2*r + Double(count-1)*f.space.xs
        let x = box.x + (box.width-span)/2 + r + Double(ordinal)*(2*r+f.space.xs)
        let y = box.y + box.height - (compact ? f.space.xs : f.space.sm) - r
        guard count > 0, span <= box.width-2*(compact ? f.space.xs : f.layout.contentInset) else { throw GraphicsError.annotationOverflow }
        let primitive: Primitive
        let role: ComponentRole
        func point(_ dx: Double,_ dy: Double) -> Point { Point(x:x+dx,y:y+dy) }
        switch mark {
        case .accent:
            role = .annotationDot
            primitive = .circle(x:x,y:y,radius:r,fill:theme.accent)
        case .warm:
            role = .annotationGlyph
            primitive = .polygon([point(0,-r),point(r,0),point(0,r),point(-r,0)],fill:theme.warm)
        case .secondary:
            role = .annotationGlyph
            let t = compact ? min(f.stroke.normal,r/2) : f.stroke.normal
            primitive = .polygon([point(-t,-r),point(t,-r),point(t,-t),point(r,-t),
                point(r,t),point(t,t),point(t,r),point(-t,r),point(-t,t),point(-r,t),
                point(-r,-t),point(-t,-t)],fill:theme.secondary)
        }
        return SceneElement(role:role,anchor:anchor,primitive:primitive,accessibilityLabel:mark.rawValue)
    }
    /// Supplied lines broken at spaces, words that are wider than a line with a hyphen, and at most `most` lines.
    /// `cut` says that an ellipsis stands for the rest.
    func broken(_ body: String,width: Double,size: Double,display: Bool = false,most: Int = .max) throws -> (lines: [String],cut: Bool) {
        func fits(_ text: String) throws -> Bool { try measured(text,size:size,color:theme.ink,display:display).metrics.width <= width }
        var lines: [String] = []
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
                    head = Hyphenation.place(in:current,upTo:head) ?? head
                    lines.append(current.prefix(head)+"-")
                    current = String(current.dropFirst(head))
                }
            }
            if !current.isEmpty { lines.append(current) }
        }
        guard lines.count > most, most > 0 else { return (lines,false) }
        lines = Array(lines.prefix(most))
        while lines[most-1].count > 1, try !fits(lines[most-1]+"…") { lines[most-1].removeLast() }
        lines[most-1] += "…"
        return (lines,true)
    }
}
