import Foundation
import TemporalCore
import TemporalDesign

/// Placeholders for the decoration zones of a month sheet (§9): image band,
/// side image, marker strip, frame and corner ornaments. Each image zone is
/// one `image-zone` element anchored to the month, with the zone's ratio in
/// its accessible name, so real month artwork can take the slot later.
/// Placeholder motifs are deterministic per month, ratio and density.
struct SheetDecorationPainter {
    /// The month sheet whose frame, band, side and marker are drawn by `background()`.
    /// Day and week sheets (TG11) only use `image(_:)` and leave it nil.
    let geometry: MonthSheetGeometry?
    let unit: Double
    /// Size of the visible placeholder label.
    let labelSize: Double
    let month: SheetMonth
    let paper: SheetColor
    let muted: String
    let labelFace: String
    let measurer: any TextMeasurer
    /// Supplied month artwork per zone; a zone without artwork shows its placeholder.
    var artwork: [MonthSheetGeometry.ImageZone.Kind: SheetArtwork] = [:]

    init(geometry: MonthSheetGeometry,month: SheetMonth,paper: SheetColor,muted: String,labelFace: String,
         measurer: any TextMeasurer,artwork: [MonthSheetGeometry.ImageZone.Kind: SheetArtwork] = [:]) {
        self.init(geometry:geometry,unit:geometry.u,labelSize:max(6,geometry.weekColumn?.fontSize ?? geometry.dayFontSize*0.56),
                  month:month,paper:paper,muted:muted,labelFace:labelFace,measurer:measurer,artwork:artwork)
    }
    init(geometry: MonthSheetGeometry?,unit: Double,labelSize: Double,month: SheetMonth,paper: SheetColor,muted: String,
         labelFace: String,measurer: any TextMeasurer,artwork: [MonthSheetGeometry.ImageZone.Kind: SheetArtwork] = [:]) {
        self.geometry = geometry; self.unit = unit; self.labelSize = labelSize; self.month = month; self.paper = paper
        self.muted = muted; self.labelFace = labelFace; self.measurer = measurer; self.artwork = artwork
    }

    /// Placeholder hue per month, January to December.
    static let palette: [SheetColor] = [
        .init(84,112,158), .init(112,122,168), .init(98,146,120), .init(132,168,96),
        .init(196,160,70), .init(210,128,84), .init(196,98,78), .init(176,120,60),
        .init(150,110,70), .init(160,84,64), .init(110,100,120), .init(152,60,56)]

    var hue: SheetColor { Self.palette[(month.monthNumber-1+12)%12] }
    /// Mix of the month hue towards the paper; k = 0 is the hue, 1 the paper.
    func tint(_ k: Double) -> SheetColor { hue.mix(paper,k) }

    /// Elements below the calendar content: frame, zones, marker.
    func background() throws -> [SceneElement] {
        var out: [SceneElement] = []
        let anchor = month.projection.month
        guard let geometry else { return [] }
        if let fr = geometry.frame {
            switch fr.style {
            case .line:
                let t = fr.width, r = fr.rect
                out.append(SceneElement(role:.sheetFrame,anchor:anchor,primitive:.rect(
                    Rect(x:r.x+t/2,y:r.y+t/2,width:r.width-t,height:r.height-t),fill:nil,stroke:hue.hex,strokeWidth:t,radius:0)))
            case .band:
                out += frameBand(fr)
            }
        }
        for zone in [geometry.band,geometry.side].compactMap({ $0 }) { out += try image(zone) }
        if let strip = geometry.marker { out += marker(strip) }
        if let fr = geometry.frame { for corner in fr.corners { out += ornament(fr,corner) } }
        return out
    }

    // MARK: Image zones

    func image(_ zone: MonthSheetGeometry.ImageZone) throws -> [SceneElement] {
        let r = zone.rect, base = tint(0.86), anchor = month.projection.month
        let ratio = Self.ratioLabel(zone.ratio)
        if let art = artwork[zone.kind] {
            let name = "\(month.artworkName) \(month.monthName) \(month.year)"
            return [SceneElement(role:.imageZone,anchor:anchor,primitive:.image(r,try art.image(for:zone.ratio)),
                                 accessibilityLabel:art.title.map { name+": "+$0 } ?? name)]
        }
        var out = [SceneElement(role:.imageZone,anchor:anchor,primitive:.rect(r,fill:base.hex,stroke:nil,strokeWidth:0,radius:0),
                                accessibilityLabel:"\(month.artworkName) \(month.monthName) \(month.year) (\(month.placeholderWord) \(ratio))")]
        var rng = SheetRandom(seed:UInt64(month.monthNumber*1000+(zone.kind == .band ? 1 : 2)+Int((zone.ratio*10).rounded())))
        let dense = zone.density == .dense
        let n: Int = zone.kind == .band
            ? Int(Double(dense ? 20 : 8)*max(1,min(zone.ratio,7)/3).squareRoot())
            : (dense ? 16 : 7)
        let s = min(r.width,r.height)
        for i in 0..<n {
            let fx, fy, radius: Double
            if zone.kind == .band {
                // Mass at the sides; an airy band keeps its middle quiet.
                let sideSign = i%2 == 0 ? -1.0 : 1.0
                let spread = dense ? 0.30 : 0.38
                fx = 0.5+sideSign*(0.5-spread*pow(rng.next(),1.7))
                fy = rng.uniform(0.25,1.05)
                radius = s*rng.uniform(0.22,0.48)*(dense ? 1 : 0.75)
            } else {
                fx = 0.5+rng.gauss()*(dense ? 0.17 : 0.24)
                fy = 0.55+rng.gauss()*0.18
                radius = s*rng.uniform(0.10,0.26)*(dense ? 1 : 0.7)
            }
            let shade = [0.0,0.15,0.3,-0.15][rng.index(4)]
            let colour = shade >= 0 ? tint(shade) : hue.scaled(1+shade)
            let alpha = (dense ? 0.75 : 0.45)*rng.uniform(0.7,1.0)
            let rx = radius*rng.uniform(0.8,1.3), ry = radius*rng.uniform(0.7,1.1)
            let cx = r.x+fx*r.width, cy = r.y+fy*r.height
            // Soft edge without alpha: a wide halo, then the core, both blended onto the zone tint.
            for (scale,weight) in [(1.0,0.28),(0.84,0.5),(0.66,0.72),(0.46,0.9)] {
                let points = Self.clip(Self.ellipse(cx,cy,rx*scale,ry*scale,segments:28),to:r)
                guard points.count >= 3 else { continue }
                out.append(SceneElement(role:.imagePlaceholder,anchor:anchor,
                                        primitive:.polygon(points,fill:base.mix(colour,alpha*weight).hex)))
            }
        }
        out.append(SceneElement(role:.imagePlaceholder,anchor:anchor,primitive:.rect(
            Rect(x:r.x+0.375,y:r.y+0.375,width:r.width-0.75,height:r.height-0.75),fill:nil,stroke:muted,strokeWidth:0.75,radius:0)))
        // Visible label on a paper chip, bottom left, when the zone has room for it.
        let size = labelSize
        let text = "\(month.placeholderWord) \(ratio)"
        let w = try measurer.measure(text,style:TextStyle(fontFamily:labelFace,size:size,color:muted)).width
        let pad = size*0.45, chipH = size*1.5
        if w+2*pad+2*unit*0.5 <= r.width, chipH+unit <= r.height {
            let x = r.x+unit*0.5, y = r.y+r.height-unit*0.5-chipH
            out.append(SceneElement(role:.imagePlaceholder,anchor:anchor,primitive:.rect(
                Rect(x:x,y:y,width:w+2*pad,height:chipH),fill:paper.hex,stroke:nil,strokeWidth:0,radius:chipH*0.2)))
            out.append(SceneElement(role:.imagePlaceholder,anchor:anchor,primitive:.text(
                text,x:x+pad,baseline:y+chipH*0.5+size*0.35,style:TextStyle(fontFamily:labelFace,size:size,color:muted))))
        }
        return out
    }

    /// Marker strip: the month hue fading towards its tint, top to bottom.
    func marker(_ r: Rect) -> [SceneElement] {
        let steps = 16, anchor = month.projection.month
        let h = r.height/Double(steps)
        return (0..<steps).map { i in
            let k = 0.45*Double(i)/Double(steps-1)
            return SceneElement(role:.markerStrip,anchor:anchor,primitive:.rect(
                Rect(x:r.x,y:r.y+Double(i)*h,width:r.width,height:i == steps-1 ? h : h+0.5),
                fill:tint(k).hex,stroke:nil,strokeWidth:0,radius:0))
        }
    }

    // MARK: Frame

    func frameBand(_ fr: MonthSheetGeometry.Frame) -> [SceneElement] {
        let r = fr.rect, t = fr.width, anchor = month.projection.month
        let sides = [Rect(x:r.x,y:r.y,width:r.width,height:t),
                     Rect(x:r.x,y:r.y+r.height-t,width:r.width,height:t),
                     Rect(x:r.x,y:r.y+t,width:t,height:r.height-2*t),
                     Rect(x:r.x+r.width-t,y:r.y+t,width:t,height:r.height-2*t)]
        let base = tint(0.6)
        var out = sides.map { SceneElement(role:.sheetFrame,anchor:anchor,primitive:.rect($0,fill:base.hex,stroke:nil,strokeWidth:0,radius:0)) }
        var rng = SheetRandom(seed:UInt64(month.monthNumber*77))
        let perimeter = 2*(r.width+r.height)
        let n = Int(perimeter/(t*0.9))
        for i in 0..<n {
            let d = Double(i)/Double(n)*perimeter
            let p: Point
            if d < r.width { p = Point(x:r.x+d,y:r.y+t/2) }
            else if d < r.width+r.height { p = Point(x:r.x+r.width-t/2,y:r.y+d-r.width) }
            else if d < 2*r.width+r.height { p = Point(x:r.x+r.width-(d-r.width-r.height),y:r.y+r.height-t/2) }
            else { p = Point(x:r.x+t/2,y:r.y+r.height-(d-2*r.width-r.height)) }
            let cx = p.x+rng.uniform(-1,1)*t*0.3, cy = p.y+rng.uniform(-1,1)*t*0.3
            let rx = t*rng.uniform(0.5,0.9), ry = t*rng.uniform(0.4,0.8)
            let colour = tint([0,0.2,0][rng.index(3)])
            guard let clip = sides.first(where:{ cx >= $0.x && cx <= $0.x+$0.width && cy >= $0.y && cy <= $0.y+$0.height })
            else { continue }
            let points = Self.clip(Self.ellipse(cx,cy,rx,ry,segments:16),to:clip)
            guard points.count >= 3 else { continue }
            out.append(SceneElement(role:.sheetFrame,anchor:anchor,primitive:.polygon(points,fill:base.mix(colour,0.5).hex)))
        }
        return out
    }

    /// Corner ornament: a paper disc interrupts the frame, three quarter arcs grow inwards.
    func ornament(_ fr: MonthSheetGeometry.Frame,_ corner: SheetCorner) -> [SceneElement] {
        let c = fr.centre(of:corner), q = fr.cornerSize, anchor = month.projection.month
        let sx = corner.isLeft ? 1.0 : -1.0, sy = corner.isTop ? 1.0 : -1.0
        func circle(_ x: Double,_ y: Double,_ radius: Double,_ colour: SheetColor) -> SceneElement {
            SceneElement(role:.cornerOrnament,anchor:anchor,primitive:.circle(x:Self.round(x),y:Self.round(y),
                                                                              radius:Self.round(radius),fill:colour.hex))
        }
        var out = [circle(c.x,c.y,q*0.30,paper)]
        let stroke = max(0.8,q*0.035)
        for (i,rr) in [0.46,0.36,0.26].enumerated() {
            let colour = paper.mix(hue,0.35+0.2*Double(i))
            var outer: [Point] = [], inner: [Point] = []
            for j in 0...18 {
                let a = Double(j)/18 * .pi/2
                outer.append(Point(x:c.x+sx*cos(a)*(q*rr+stroke/2),y:c.y+sy*sin(a)*(q*rr+stroke/2)))
                inner.append(Point(x:c.x+sx*cos(a)*(q*rr-stroke/2),y:c.y+sy*sin(a)*(q*rr-stroke/2)))
            }
            out.append(SceneElement(role:.cornerOrnament,anchor:anchor,primitive:.polygon(
                (outer+inner.reversed()).map(Self.round),fill:colour.hex)))
        }
        for j in 0..<5 {
            let a = (Double(j)+0.5)/5 * .pi/2
            out.append(circle(c.x+sx*cos(a)*q*0.40,c.y+sy*sin(a)*q*0.40,q*0.07,paper.mix(hue,0.85)))
        }
        out.append(circle(c.x,c.y,q*0.16,paper.mix(hue,0.95)))
        out.append(circle(c.x+sx*q*0.18,c.y+sy*q*0.18,q*0.09,tint(0.3)))
        return out
    }

    // MARK: Geometry helpers

    static func round(_ v: Double) -> Double { (v*100).rounded()/100 }
    static func round(_ p: Point) -> Point { Point(x:round(p.x),y:round(p.y)) }

    static func ellipse(_ cx: Double,_ cy: Double,_ rx: Double,_ ry: Double,segments: Int) -> [Point] {
        (0..<segments).map { i in
            let a = Double(i)/Double(segments)*2 * .pi
            return Point(x:cx+rx*cos(a),y:cy+ry*sin(a))
        }
    }

    /// Sutherland–Hodgman clip of a polygon to an axis-aligned rectangle.
    static func clip(_ polygon: [Point],to r: Rect) -> [Point] {
        typealias Edge = (inside: (Point) -> Bool,cross: (Point,Point) -> Point)
        func lerp(_ a: Point,_ b: Point,_ t: Double) -> Point { Point(x:a.x+(b.x-a.x)*t,y:a.y+(b.y-a.y)*t) }
        let x0 = r.x, x1 = r.x+r.width, y0 = r.y, y1 = r.y+r.height
        let edges: [Edge] = [
            ({ $0.x >= x0 },{ a,b in lerp(a,b,(x0-a.x)/(b.x-a.x)) }),
            ({ $0.x <= x1 },{ a,b in lerp(a,b,(x1-a.x)/(b.x-a.x)) }),
            ({ $0.y >= y0 },{ a,b in lerp(a,b,(y0-a.y)/(b.y-a.y)) }),
            ({ $0.y <= y1 },{ a,b in lerp(a,b,(y1-a.y)/(b.y-a.y)) })]
        var out = polygon
        for edge in edges {
            guard let last = out.last else { return [] }
            var next: [Point] = [], previous = last
            for p in out {
                switch (edge.inside(p),edge.inside(previous)) {
                case (true,true): next.append(p)
                case (true,false): next.append(edge.cross(previous,p)); next.append(p)
                case (false,true): next.append(edge.cross(previous,p))
                case (false,false): break
                }
                previous = p
            }
            out = next
        }
        return out.map(round)
    }

    /// "3:1", "4:1", "1:1", "3:4", "2:3" — the smallest whole pair within 1 %.
    static func ratioLabel(_ ratio: Double) -> String {
        for b in 1...12 {
            let a = (ratio*Double(b)).rounded()
            if a >= 1, abs(a/Double(b)-ratio) <= ratio*0.01 { return "\(Int(a)):\(b)" }
        }
        return String(format:"%.2f:1",ratio)
    }
}

/// sRGB colour with 8-bit channels, for placeholder tints without alpha.
struct SheetColor: Equatable {
    var r, g, b: Double
    init(_ r: Double,_ g: Double,_ b: Double) { self.r = r; self.g = g; self.b = b }
    init?(hex: String) {
        let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard digits.count == 6, let v = UInt32(digits,radix:16) else { return nil }
        self.init(Double(v >> 16 & 0xff),Double(v >> 8 & 0xff),Double(v & 0xff))
    }
    /// Linear mix towards `other`: k = 0 keeps self, 1 gives other.
    func mix(_ other: SheetColor,_ k: Double) -> SheetColor {
        SheetColor(r+(other.r-r)*k,g+(other.g-g)*k,b+(other.b-b)*k)
    }
    func scaled(_ f: Double) -> SheetColor { SheetColor(r*f,g*f,b*f) }
    var hex: String {
        func byte(_ v: Double) -> String {
            let n = Int(min(255,max(0,v.rounded())))
            let s = String(n,radix:16,uppercase:true)
            return n < 16 ? "0"+s : s
        }
        return "#"+byte(r)+byte(g)+byte(b)
    }
}

/// SplitMix64: the same motif on every platform and run.
struct SheetRandom {
    var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    mutating func nextBits() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    /// Uniform in [0, 1).
    mutating func next() -> Double { Double(nextBits() >> 11)/Double(UInt64(1) << 53) }
    mutating func uniform(_ a: Double,_ b: Double) -> Double { a+(b-a)*next() }
    mutating func index(_ n: Int) -> Int { Int(next()*Double(n))%n }
    /// Standard normal (Box–Muller).
    mutating func gauss() -> Double {
        let u1 = max(next(),1e-12), u2 = next()
        return (-2*log(u1)).squareRoot()*cos(2 * .pi*u2)
    }
}
